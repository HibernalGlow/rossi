//! Freya Rossi 的跨进程同步状态。锁文件必须保留，不可一边持锁一边删除重建。

use std::fs::{self, File, OpenOptions, TryLockError};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

use anyhow::{Context, Result, ensure};

pub(crate) struct SyncState {
    dir: PathBuf,
    _lock: Option<File>,
}

fn is_lock_unsupported(error: &io::Error) -> bool {
    error.kind() == io::ErrorKind::Unsupported
        || matches!(error.raw_os_error(), Some(95 | 38 | 45))
}

impl SyncState {
    pub(crate) fn try_acquire(root: &Path) -> Result<Option<Self>> {
        let dir = state_dir(root)?;
        let lock = open_lock(&dir.join("cloud.lock"))?;
        match lock.try_lock() {
            Ok(()) => Ok(Some(Self {
                dir,
                _lock: Some(lock),
            })),
            Err(TryLockError::WouldBlock) => Ok(None),
            Err(TryLockError::Error(error)) if is_lock_unsupported(&error) => Ok(Some(Self {
                dir,
                _lock: None,
            })),
            Err(TryLockError::Error(error)) => Err(error).context("lock Freya cloud sync"),
        }
    }

    pub(crate) fn sync_skwir(&self, remote: Option<&str>) -> Result<Option<String>> {
        skwir_sync::sync(&self.dir, remote)
    }

    pub(crate) fn read_settings_meta(&self) -> Result<Option<String>> {
        let meta = read_optional(&self.dir.join("settings-meta-v3.json"))?;
        if let Some(ref json) = meta {
            validate_meta(json)?;
        }
        Ok(meta)
    }

    pub(crate) fn write_settings_meta(&self, json: &str) -> Result<()> {
        validate_meta(json)?;
        publish(&self.dir, "settings-meta-v3.json", json)
    }
}

fn validate_meta(json: &str) -> Result<()> {
    let value: serde_json::Value =
        serde_json::from_str(json).context("read Freya settings metadata")?;
    ensure!(value.is_object(), "invalid Freya settings metadata");
    Ok(())
}

pub(crate) fn device_id(root: &Path, candidate: &str) -> Result<String> {
    let dir = state_dir(root)?;
    // The startup lock is independent of cloud IO. Both apps can start while a
    // sync is running, yet only one may initialize the durable identity.
    // On Android FUSE shared storage where POSIX flock is unsupported, proceed
    // with atomic temp-file publish instead of failing startup.
    let lock = open_lock(&dir.join("identity.lock"))?;
    if let Err(error) = lock.lock()
        && !is_lock_unsupported(&error)
    {
        return Err(error).context("lock Freya sync identity");
    }
    if let Some(existing) = read_optional(&dir.join("device-id"))? {
        ensure!(valid_id(&existing), "invalid Freya sync device ID");
        return Ok(existing);
    }
    ensure!(valid_id(candidate), "invalid legacy sync device ID");
    publish(&dir, "device-id", candidate)?;
    Ok(candidate.to_owned())
}

fn valid_id(id: &str) -> bool {
    !id.is_empty()
        && id.len() <= 128
        && id
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || c == b'-' || c == b'_')
}

fn state_dir(root: &Path) -> Result<PathBuf> {
    let dir = root.join("sync");
    match fs::create_dir(&dir) {
        Ok(()) => Ok(dir),
        Err(error) if error.kind() == io::ErrorKind::AlreadyExists => {
            ensure!(
                fs::symlink_metadata(&dir)?.is_dir(),
                "invalid Freya sync directory"
            );
            Ok(dir)
        }
        Err(error) => Err(error).context("create Freya sync directory"),
    }
}

fn open_lock(path: &Path) -> Result<File> {
    OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(path)
        .context("open Freya sync lock")
}

fn read_optional(path: &Path) -> Result<Option<String>> {
    match fs::read_to_string(path) {
        Ok(data) => Ok(Some(data)),
        Err(error) if error.kind() == io::ErrorKind::NotFound => Ok(None),
        Err(error) => Err(error).context("read Freya sync state"),
    }
}

fn publish(dir: &Path, name: &str, contents: &str) -> Result<()> {
    let mut temp = tempfile::NamedTempFile::new_in(dir)?;
    temp.write_all(contents.as_bytes())?;
    temp.as_file().sync_all()?;
    temp.persist(dir.join(name))?;
    #[cfg(unix)]
    let _ = File::open(dir).and_then(|d| d.sync_all());
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::process::Command;

    #[test]
    fn child_process() -> Result<()> {
        let Some(root) = std::env::var_os("ROSSI_SYNC_TEST_ROOT") else {
            return Ok(());
        };
        let root = Path::new(&root);
        assert_eq!(device_id(root, "other-shell-id")?, "first-shell-id");
        let state = SyncState::try_acquire(root)?;
        if std::env::var_os("ROSSI_SYNC_TEST_BUSY").is_some() {
            assert!(state.is_none());
        } else {
            let state = state.expect("child can lock after release");
            assert_eq!(
                state.read_settings_meta()?.as_deref(),
                Some(r#"{"reader":{}}"#)
            );
            state.write_settings_meta(r#"{"plugins":{}}"#)?;
        }
        Ok(())
    }

    #[test]
    fn processes_share_identity_metadata_and_lease() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let root = dir.path();
        assert_eq!(device_id(root, "first-shell-id")?, "first-shell-id");
        let state = SyncState::try_acquire(root)?.expect("parent gets lock");
        assert!(SyncState::try_acquire(root)?.is_none());
        assert!(state.read_settings_meta()?.is_none());
        state.write_settings_meta(r#"{"reader":{}}"#)?;
        assert!(state.write_settings_meta("[]").is_err());
        let child = |busy: bool| -> Result<()> {
            let mut command = Command::new(std::env::current_exe()?);
            command
                .args(["--exact", "freya_sync::tests::child_process"])
                .env("ROSSI_SYNC_TEST_ROOT", root)
                .env_remove("ROSSI_SYNC_TEST_BUSY");
            if busy {
                command.env("ROSSI_SYNC_TEST_BUSY", "1");
            }
            let result = command.output()?;
            assert!(
                result.status.success(),
                "{}",
                String::from_utf8_lossy(&result.stdout)
            );
            Ok(())
        };
        child(true)?;
        drop(state);
        child(false)?;
        let state = SyncState::try_acquire(root)?.expect("child released");
        assert_eq!(
            state.read_settings_meta()?.as_deref(),
            Some(r#"{"plugins":{}}"#)
        );
        Ok(())
    }

    #[test]
    fn invalid_device_id_fails_without_regenerating() -> Result<()> {
        let dir = tempfile::tempdir()?;
        let device_file = state_dir(dir.path())?.join("device-id");
        fs::write(&device_file, "")?;
        assert!(device_id(dir.path(), "alternate-shell-id").is_err());
        assert_eq!(fs::read_to_string(device_file)?, "");
        Ok(())
    }

    #[test]
    fn lock_unsupported_errors_are_recognized_for_fuse_fallback() {
        assert!(is_lock_unsupported(&io::Error::new(
            io::ErrorKind::Unsupported,
            "lock() not supported",
        )));
        assert!(is_lock_unsupported(&io::Error::from_raw_os_error(95)));
        assert!(is_lock_unsupported(&io::Error::from_raw_os_error(38)));
        assert!(!is_lock_unsupported(&io::Error::new(
            io::ErrorKind::PermissionDenied,
            "denied",
        )));
    }
}
