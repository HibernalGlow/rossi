use std::path::PathBuf;

use anyhow::Result;
use freya_core::{
    FreyaProjectPrepareRequest, ensure_venire_project, inspect_rossi_project,
    prepare_rossi_project,
};

pub fn freya_prepare_rossi_json(
    platform_override_root: Option<String>,
    app_private_root: Option<String>,
    has_storage_permission: bool,
    allow_fresh_init: bool,
    register_venire: bool,
) -> Result<String> {
    let req = FreyaProjectPrepareRequest {
        platform: None,
        platform_override_root: platform_override_root
            .filter(|s| !s.trim().is_empty())
            .map(PathBuf::from),
        has_storage_permission,
        app_private_root: app_private_root
            .filter(|s| !s.trim().is_empty())
            .map(PathBuf::from),
        legacy_db_paths: Vec::new(),
        allow_fresh_init,
        env_overrides: Default::default(),
    };
    let res = prepare_rossi_project(&req);
    if register_venire
        && has_storage_permission
        && matches!(
            res.status,
            freya_core::FreyaStatus::Active
                | freya_core::FreyaStatus::Migrated
                | freya_core::FreyaStatus::InitializedFresh
        )
    {
        let _ = ensure_venire_project(&req);
    }
    Ok(serde_json::to_string(&res)?)
}

pub fn freya_inspect_rossi_json(
    platform_override_root: Option<String>,
    has_storage_permission: bool,
) -> Result<String> {
    let req = FreyaProjectPrepareRequest {
        platform: None,
        platform_override_root: platform_override_root
            .filter(|s| !s.trim().is_empty())
            .map(PathBuf::from),
        has_storage_permission,
        app_private_root: None,
        legacy_db_paths: Vec::new(),
        allow_fresh_init: false,
        env_overrides: Default::default(),
    };
    let res = inspect_rossi_project(&req);
    Ok(serde_json::to_string(&res)?)
}
