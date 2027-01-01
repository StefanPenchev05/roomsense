//! Crypto adapters. Secrets never enter tracing spans or the domain User.
use crate::{
    application::{AccessError::*, AccessResult, Issued, Purpose, Secret, Tokens},
    config::HashCost,
    domains::identity::{application::Passwords, domain::PasswordHash},
};
use argon2::{
    Algorithm, Argon2, Params, Version,
    password_hash::{PasswordHasher, PasswordVerifier, phc::PasswordHash as Phc},
};
use base64::{Engine, engine::general_purpose::URL_SAFE_NO_PAD};
use sha2::{Digest, Sha256};
use std::sync::Arc;
use tokio::sync::Semaphore;

pub struct OpaqueTokens;

fn prefix(purpose: Purpose) -> &'static str {
    match purpose {
        Purpose::Session => "rsu_",
        Purpose::Reset => "rsr_",
        Purpose::Device => "rsd_",
    }
}

impl Tokens for OpaqueTokens {
    fn issue(&self, purpose: Purpose) -> AccessResult<Issued> {
        let mut bytes = zeroize::Zeroizing::new([0u8; 32]);
        getrandom::fill(bytes.as_mut()).map_err(|_| Unavailable)?;
        let mut raw = Secret::new(prefix(purpose).into());
        URL_SAFE_NO_PAD.encode_string(*bytes, &mut raw);
        Ok(Issued {
            digest: self.digest(purpose, &raw)?,
            raw,
        })
    }

    fn digest(&self, purpose: Purpose, raw: &str) -> AccessResult<[u8; 32]> {
        let body = raw.strip_prefix(prefix(purpose)).ok_or(Unauthorized)?;
        if body.len() != 43 || URL_SAFE_NO_PAD.decode_slice(body, &mut [0u8; 32]).is_err() {
            return Err(Unauthorized);
        }
        Ok(Sha256::digest(raw.as_bytes()).into())
    }
}

pub struct ArgonPasswords {
    engine: Argon2<'static>,
    slots: Arc<Semaphore>,
}

impl ArgonPasswords {
    pub fn new(cost: HashCost) -> Self {
        let params = Params::new(cost.memory, cost.iterations, cost.lanes, Some(32))
            .expect("validated Argon2 cost");
        Self {
            engine: Argon2::new(Algorithm::Argon2id, Version::V0x13, params),
            slots: Arc::new(Semaphore::new(cost.concurrency as usize)),
        }
    }

    async fn run<T: Send + 'static>(
        &self,
        password: &Secret,
        work: impl FnOnce(Argon2<'static>, Secret) -> AccessResult<T> + Send + 'static,
    ) -> AccessResult<T> {
        if password.is_empty() || password.len() > 1024 {
            return Err(Invalid);
        }
        let permit = self
            .slots
            .clone()
            .try_acquire_owned()
            .map_err(|_| Limited)?;
        let engine = self.engine.clone();
        let password = password.clone();
        tokio::task::spawn_blocking(move || {
            // Cancellation of the HTTP future must not release a running job's permit.
            let _permit = permit;
            work(engine, password)
        })
        .await
        .map_err(|_| Unavailable)?
    }
}

fn encode(engine: &Argon2<'_>, password: &Secret) -> AccessResult<PasswordHash> {
    let mut salt = [0u8; 16];
    getrandom::fill(&mut salt).map_err(|_| Unavailable)?;
    let hash = engine
        .hash_password_with_salt(password.as_bytes(), &salt)
        .map_err(|_| Unavailable)?;
    Ok(PasswordHash::new(hash.to_string()).expect("non-empty PHC"))
}

fn parse(encoded: &PasswordHash) -> Option<(Phc, Params)> {
    // Verification uses the costs from storage. Bound those independently of the write policy.
    if encoded.0.len() > 256 {
        return None;
    }
    let phc = Phc::new(&encoded.0).ok()?;
    let params = Params::try_from(&phc).ok()?;
    if phc.algorithm.as_str() != "argon2id"
        || phc.version != Some(19)
        || phc.salt.as_ref()?.len() < 16
        || phc.hash.as_ref()?.len() != 32
        || !(19456..=65536).contains(&params.m_cost())
        || !(2..=6).contains(&params.t_cost())
        || !(1..=4).contains(&params.p_cost())
    {
        return None;
    }
    Some((phc, params))
}

impl Passwords for ArgonPasswords {
    async fn hash(&self, password: &Secret) -> AccessResult<PasswordHash> {
        self.run(password, |engine, secret| encode(&engine, &secret))
            .await
    }

    async fn verify(
        &self,
        password: &Secret,
        encoded: Option<&PasswordHash>,
    ) -> AccessResult<bool> {
        let parsed = encoded.and_then(parse);
        self.run(password, move |engine, secret| {
            if let Some((phc, _)) = parsed {
                Ok(engine.verify_password(secret.as_bytes(), &phc).is_ok())
            } else {
                encode(&engine, &secret)?;
                Ok(false)
            }
        })
        .await
    }

    fn needs_rehash(&self, encoded: &PasswordHash) -> bool {
        let policy = self.engine.params();
        parse(encoded).is_none_or(|(_, p)| {
            &p != policy && p.m_cost() <= policy.m_cost() && p.t_cost() <= policy.t_cost()
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{
        config::{AuthConfig, Environment},
        domains::identity::application::accepts_password,
    };
    #[test]
    fn tokens_are_random_canonical_and_scoped() {
        let first = OpaqueTokens.issue(Purpose::Session).unwrap();
        let second = OpaqueTokens.issue(Purpose::Session).unwrap();
        assert_ne!(first.digest, second.digest);
        assert_eq!(first.raw.len(), 47);
        assert!(OpaqueTokens.digest(Purpose::Device, &first.raw).is_err());
        assert!(OpaqueTokens.digest(Purpose::Reset, &first.raw).is_err());
        assert!(!accepts_password("short", 15));
        assert!(accepts_password(&"é".repeat(512), 15));
        assert!(!accepts_password(&"é".repeat(513), 15));
    }
    #[tokio::test]
    async fn salts_verification_rehash_and_bounded_admission() {
        let mut cost = AuthConfig::defaults(Environment::Test).cost;
        cost.concurrency = 1;
        let h = ArgonPasswords::new(cost);
        let pass = Secret::new("a long test phrase".into());
        let (one, two) = tokio::join!(h.hash(&pass), h.hash(&pass));
        assert!(matches!(two, Err(Limited)));
        let first = one.unwrap();
        let second = h.hash(&pass).await.unwrap();
        assert_ne!(
            parse(&first).unwrap().0.salt,
            parse(&second).unwrap().0.salt
        );
        assert!(h.verify(&pass, Some(&first)).await.unwrap());
        assert!(
            !h.verify(&Secret::new("wrong".into()), Some(&first))
                .await
                .unwrap()
        );
        assert!(
            !h.verify(&pass, PasswordHash::new("bad".into()).as_ref())
                .await
                .unwrap()
        );
        assert!(!h.needs_rehash(&first));
        cost.iterations += 1;
        let upgraded = ArgonPasswords::new(cost);
        assert!(upgraded.needs_rehash(&first));
        assert!(!h.needs_rehash(&upgraded.hash(&pass).await.unwrap()));
        assert!(parse(&PasswordHash::new(first.0.replace("19456", "99999999")).unwrap()).is_none());
        assert!(matches!(
            h.hash(&Secret::new("a".repeat(1025))).await,
            Err(Invalid)
        ));
    }

    /// Run with cargo test --release --lib measure_argon -- --nocapture on target hardware.
    #[cfg(not(debug_assertions))]
    #[tokio::test]
    async fn measure_argon_default_cost() {
        let h = ArgonPasswords::new(AuthConfig::defaults(Environment::Test).cost);
        let pass = Secret::new("an isolated synthetic phrase".into());
        let hash = h.hash(&pass).await.unwrap();
        let mut samples = Vec::new();
        for _ in 0..30 {
            let start = std::time::Instant::now();
            assert!(h.verify(&pass, Some(&hash)).await.unwrap());
            samples.push(start.elapsed());
        }
        samples.sort_unstable();
        println!(
            "30 sequential verifications, median {:?}, p95 {:?}",
            (samples[14] + samples[15]) / 2,
            samples[28]
        );
    }
}
