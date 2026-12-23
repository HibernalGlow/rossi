//! 桌面端只执行 Skwir 的单步操作。批次、回收站、冲突选项和撤销仍归 Rossi 会话。
use super::*;
use skwir_core::op::{self, EntryRef, Operation, StepContext, StepStatus};
use std::ffi::OsString;
use std::sync::atomic::AtomicU64;

fn name(path: &Path) -> FileOpResult<OsString> {
    path.file_name()
        .map(OsString::from)
        .ok_or_else(|| FileOpError::new("EINVAL", format!("路径缺少文件名: {}", path.display())))
}

fn parent(path: &Path) -> PathBuf {
    path.parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or(Path::new("."))
        .to_owned()
}

fn entry(path: &Path) -> FileOpResult<EntryRef> {
    // 这次请求只针对给定路径。途中被重命名时，不跟踪到另一个名字继续操作。
    if path.file_name().is_none() {
        return Err(FileOpError::new("EINVAL", "不能操作根目录或父目录"));
    }
    EntryRef::from_path(path)
        .map(|r| r.with_only_name(false))
        .ok_or_else(|| match fs::symlink_metadata(path) {
            Err(error) => FileOpError::from_io(error, path),
            Ok(_) => FileOpError::new("EIO", format!("无法识别文件: {}", path.display())),
        })
}

fn run(step: impl Operation, target: &Path, creating: bool) -> FileOpResult<()> {
    let ctx = StepContext::detached();
    match step.check(&ctx) {
        StepStatus::Pending { .. } => {}
        StepStatus::AlreadyDone if creating => return Err(FileOpError::exists(target)),
        StepStatus::AlreadyDone => {
            return Err(FileOpError::new(
                "ENOENT",
                format!("路径已不存在: {}", target.display()),
            ));
        }
        StepStatus::LeftOut { reason } => return Err(FileOpError::new("ESTALE", reason.say())),
        StepStatus::Conflict { reason } => {
            if creating {
                if path_exists(target)? {
                    return Err(FileOpError::exists(target));
                }
                let dir = parent(target);
                fs::metadata(&dir).map_err(|e| FileOpError::from_io(e, &dir))?;
            }
            return Err(FileOpError::new("EINVAL", reason.say()));
        }
    }
    // 仅在 Pending 时执行一次。丢弃 Skwir 的逆操作，由外层生成带守卫的 FileUndoReceipt。
    step.apply(&ctx).map(|_| ()).map_err(|error| {
        let code = error
            .chain()
            .find_map(|cause| cause.downcast_ref::<io::Error>())
            .map(error_code_of)
            .unwrap_or("EIO");
        FileOpError::new(code, format!("{}: {error:#}", target.display()))
    })
}

pub fn copy_tree(source: &Path, destination: &Path) -> FileOpResult<()> {
    run(
        op::Copy {
            entry: entry(source)?,
            dest_dir: parent(destination),
            new_name: Some(name(destination)?),
            preserve_attributes: true,
        },
        destination,
        true,
    )
}

pub fn move_entry(source: &Path, destination: &Path) -> FileOpResult<()> {
    run(
        op::Move {
            entry: entry(source)?,
            dest_dir: parent(destination),
            new_name: Some(name(destination)?),
        },
        destination,
        true,
    )
}

fn rename_at(entry: EntryRef, target: &Path) -> FileOpResult<()> {
    run(
        op::Rename {
            entry,
            new_name: name(target)?,
        },
        target,
        true,
    )
}

pub(super) fn rename_entry(source: &Path, destination: &Path) -> FileOpResult<()> {
    rename_at(entry(source)?, destination)
}

pub fn remove_at(path: &Path) -> FileOpResult<()> {
    run(
        op::Delete {
            entry: entry(path)?,
        },
        path,
        false,
    )
}

pub(super) fn create_directory(path: &Path) -> FileOpResult<()> {
    run(
        op::Mkdir {
            path: path.to_owned(),
        },
        path,
        true,
    )
}

/// 不预删覆盖目标。暂存、恢复与清理都固定原目标的身份，避免删除同名的新文件。
pub(super) fn replace(
    source: &Path,
    destination: &Path,
    execute: fn(&Path, &Path) -> FileOpResult<()>,
) -> FileOpResult<()> {
    static NEXT: AtomicU64 = AtomicU64::new(0);
    let old = entry(destination)?;
    let incoming = entry(source)?;
    if incoming.id == old.id {
        return Err(FileOpError::new("EINVAL", "不能覆盖源文件本身"));
    }
    let parked = destination.with_file_name(format!(
        ".rossi-replace-{}-{}",
        std::process::id(),
        NEXT.fetch_add(1, Ordering::Relaxed)
    ));
    let saved = EntryRef::new(old.id, &parked);
    rename_at(old, &parked)?;
    let result = incoming
        .resolve()
        .map_err(|_| FileOpError::new("ESTALE", "源文件已变更"))
        .and_then(|_| execute(source, destination));
    if let Err(error) = result {
        if let Err(restore) = rename_at(saved, destination) {
            return Err(FileOpError::new(
                error.code,
                format!(
                    "{error}，恢复失败，原内容保留在 {}: {restore}",
                    parked.display()
                ),
            ));
        }
        return Err(error);
    }
    run(op::Delete { entry: saved }, &parked, false)
}
