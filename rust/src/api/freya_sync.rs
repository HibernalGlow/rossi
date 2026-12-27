use std::path::Path;
use std::sync::Mutex;

use anyhow::{Result, anyhow};
use flutter_rust_bridge::frb;

use crate::freya_sync::{self, SyncState};

pub fn resolve_freya_sync_device_id(root: String, candidate: String) -> Result<String> {
    freya_sync::device_id(Path::new(&root), &candidate)
}

/// Holds the cross-process lock for an entire cloud-sync operation, including
/// metadata writes. An abandoned process releases it via the OS.
#[frb(opaque)]
pub struct FreyaSyncLease {
    state: Mutex<Option<SyncState>>,
}

pub fn try_begin_freya_sync(root: String) -> Result<Option<FreyaSyncLease>> {
    Ok(
        SyncState::try_acquire(Path::new(&root))?.map(|state| FreyaSyncLease {
            state: Mutex::new(Some(state)),
        }),
    )
}

impl FreyaSyncLease {
    pub fn read_settings_meta(&self) -> Result<Option<String>> {
        self.use_state(SyncState::read_settings_meta)
    }

    pub fn write_settings_meta(&self, json: String) -> Result<()> {
        self.use_state(|state| state.write_settings_meta(&json))
    }

    /// Collect or reconcile the desktop block under the existing cloud lease.
    pub fn sync_skwir(&self, remote: Option<String>) -> Result<Option<String>> {
        self.use_state(|state| state.sync_skwir(remote.as_deref()))
    }

    pub fn finish(&self) {
        self.state
            .lock()
            .unwrap_or_else(|err| err.into_inner())
            .take();
    }

    fn use_state<T>(&self, operation: impl FnOnce(&SyncState) -> Result<T>) -> Result<T> {
        let state = self
            .state
            .lock()
            .map_err(|_| anyhow!("Freya sync lease poisoned"))?;
        operation(
            state
                .as_ref()
                .ok_or_else(|| anyhow!("Freya sync lease closed"))?,
        )
    }
}
