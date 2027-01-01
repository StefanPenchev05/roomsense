use crate::{
    application::{AccessError, AccessResult, Secret},
    domains::identity::application::ResetEmail,
};
use std::sync::Mutex;

#[derive(Default)]
pub struct TestInbox(Mutex<Option<(String, Secret)>>);

impl TestInbox {
    pub fn take(&self) -> Option<(String, Secret)> {
        self.0.lock().ok()?.take()
    }
}

pub enum Mail {
    Disabled,
    Test(std::sync::Arc<TestInbox>),
    #[cfg(unix)]
    Development,
}

impl ResetEmail for Mail {
    async fn deliver(&self, recipient: String, link: Secret) -> AccessResult<()> {
        match self {
            Self::Disabled => Err(AccessError::Unavailable),
            Self::Test(inbox) => {
                *inbox.0.lock().map_err(|_| AccessError::Unavailable)? = Some((recipient, link));
                Ok(())
            }
            #[cfg(unix)]
            Self::Development => tokio::task::spawn_blocking(move || capture(recipient, link))
                .await
                .map_err(|_| AccessError::Unavailable)?
                .map_err(|_| AccessError::Unavailable),
        }
    }
}

#[cfg(unix)]
fn capture(recipient: String, link: Secret) -> std::io::Result<()> {
    use std::{
        fs::{DirBuilder, OpenOptions},
        io::Write,
        os::unix::fs::{DirBuilderExt, OpenOptionsExt},
        path::Path,
    };
    let dir = Path::new(".reset-mail");
    match DirBuilder::new().mode(0o700).create(dir) {
        Err(err) if err.kind() != std::io::ErrorKind::AlreadyExists => return Err(err),
        _ => {}
    }
    let metadata = dir.symlink_metadata()?;
    use std::os::unix::fs::PermissionsExt;
    if !metadata.is_dir() || metadata.permissions().mode() & 0o077 != 0 {
        return Err(std::io::ErrorKind::PermissionDenied.into());
    }
    let name = getrandom::u64().map_err(|_| std::io::ErrorKind::Other)?;
    let mut file = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(dir.join(format!("{name:016x}.txt")))?;
    writeln!(file, "{recipient}\n{}", link.as_str())
}
