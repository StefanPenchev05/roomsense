//! Single-process admission control. Only randomized fingerprints live in memory.
use crate::application::{AccessError, AccessResult};
use std::{
    collections::HashMap,
    hash::{BuildHasher, RandomState},
    sync::Mutex,
    time::{Duration, Instant},
};

pub struct Budget {
    state: Mutex<Window>,
    keys: RandomState,
    per_key: u32,
    total: u32,
}
struct Window {
    start: Instant,
    count: u32,
    keys: HashMap<u64, u32>,
}

impl Budget {
    pub fn new(per_key: u32, total: u32) -> Self {
        Self {
            state: Mutex::new(Window {
                start: Instant::now(),
                count: 0,
                keys: HashMap::new(),
            }),
            keys: RandomState::new(),
            per_key,
            total,
        }
    }

    pub fn admit(&self, key: &str) -> AccessResult<()> {
        let fingerprint = self.keys.hash_one(key);
        let mut window = self.state.lock().map_err(|_| AccessError::Unavailable)?;
        if window.start.elapsed() >= Duration::from_secs(60) {
            window.keys.clear();
            window.count = 0;
            window.start = Instant::now();
        }
        if window.count >= self.total {
            return Err(AccessError::Limited);
        }
        let count = window.keys.entry(fingerprint).or_default();
        if *count >= self.per_key {
            return Err(AccessError::Limited);
        }
        *count += 1;
        window.count += 1;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn bounded_under_distinct_keys_and_recovers() {
        let b = Budget::new(1, 2);
        b.admit("first").unwrap();
        assert_eq!(b.admit("first"), Err(AccessError::Limited));
        b.admit("next").unwrap();
        for n in 0..100 {
            assert_eq!(b.admit(&n.to_string()), Err(AccessError::Limited));
        }
        let mut w = b.state.lock().unwrap();
        assert_eq!(w.keys.len(), 2);
        w.start -= Duration::from_secs(61);
        drop(w);
        assert!(b.admit("first").is_ok());
    }
}
