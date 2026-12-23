//! 执行一条 `FileMutation`，并生成可撤销的回执。

use super::*;

/// 「名字 (2).ext」式顺延。Breeze 的下载链路已经在用这个约定。
pub fn unique_destination(destination: &Path) -> PathBuf {
    if matches!(path_exists(destination), Ok(false)) {
        return destination.to_path_buf();
    }
    let parent = destination.parent().map(Path::to_path_buf);
    let stem = destination
        .file_stem()
        .map(|stem| stem.to_string_lossy().into_owned())
        .unwrap_or_default();
    let extension = destination
        .extension()
        .map(|extension| extension.to_string_lossy().into_owned());
    for index in 2..10_000u32 {
        let name = match &extension {
            Some(extension) => format!("{stem} ({index}).{extension}"),
            None => format!("{stem} ({index})"),
        };
        let candidate = match &parent {
            Some(parent) => parent.join(name),
            None => PathBuf::from(name),
        };
        if matches!(path_exists(&candidate), Ok(false)) {
            return candidate;
        }
    }
    destination.to_path_buf()
}

/// 按冲突策略把目标定下来。
///
/// 返回 `(最终目标, 目标原本是否已存在)`。第二个值决定「这次操作能不能撤销」——
/// 上游也是这么用的（覆盖了别人的东西就不该把「撤销」做成「删掉它」）。
fn resolve_destination(
    destination: &Path,
    conflict: ConflictPolicy,
) -> FileOpResult<(PathBuf, bool)> {
    let existed = path_exists(destination)?;
    match conflict {
        ConflictPolicy::Fail => {
            if existed {
                return Err(FileOpError::exists(destination));
            }
            Ok((destination.to_path_buf(), false))
        }
        ConflictPolicy::Overwrite => Ok((destination.to_path_buf(), existed)),
        ConflictPolicy::KeepBoth => {
            if existed {
                let unique = unique_destination(destination);
                if unique == destination {
                    return Err(FileOpError::exists(destination));
                }
                Ok((unique, false))
            } else {
                Ok((destination.to_path_buf(), false))
            }
        }
    }
}

/// 桌面端在同一目录暂存被覆盖项。新操作失败时，只在原位仍空闲时把它移回。
/// 检查父目录的真实路径，不能把包含源的整棵目录误当成覆盖目标。
fn transfer(
    source: &Path,
    destination: &Path,
    overwrite: bool,
    execute: fn(&Path, &Path) -> FileOpResult<()>,
) -> FileOpResult<()> {
    if !overwrite {
        return execute(source, destination);
    }
    fn resolved_entry(path: &Path) -> FileOpResult<PathBuf> {
        let name = path
            .file_name()
            .ok_or_else(|| FileOpError::new("EINVAL", "路径缺少文件名"))?;
        let parent = path
            .parent()
            .filter(|p| !p.as_os_str().is_empty())
            .unwrap_or(Path::new("."));
        Ok(fs::canonicalize(parent)
            .map_err(|e| FileOpError::from_io(e, parent))?
            .join(name))
    }
    let from = resolved_entry(source)?;
    let to = resolved_entry(destination)?;
    let old = snapshot(destination)?;
    let original = snapshot(source)?;
    if from.starts_with(&to)
        || to.starts_with(&from)
        || (original.inode != 0 && original.inode == old.inode && original.device == old.device)
    {
        return Err(FileOpError::new("EINVAL", "源与覆盖目标重叠"));
    }
    platform::replace(source, destination, execute)
}

/// 执行一条变更。
///
/// 与 neoview `PlatformFileMutationProvider.#execute` 逐分支对应。
/// `create_undo` 为假时只做副作用、不生成回执（撤销本身走的就是这条路）。
pub fn execute_mutation(
    mutation: &FileMutation,
    backend: &dyn TrashBackend,
    create_undo: bool,
) -> FileOpResult<Option<FileUndoReceipt>> {
    match mutation {
        FileMutation::Copy {
            source_path,
            destination_path,
            conflict,
        } => {
            let (destination, existed) = resolve_destination(destination_path, *conflict)?;
            transfer(source_path, &destination, existed, copy_tree)?;
            if create_undo && !existed {
                Ok(Some(FileUndoReceipt {
                    original: mutation.clone(),
                    inverse: FileMutation::Delete {
                        source_path: destination.clone(),
                    },
                    guard: snapshot(&destination)?,
                    trash_item: None,
                }))
            } else {
                Ok(None)
            }
        }
        FileMutation::Move {
            source_path,
            destination_path,
            conflict,
        } => {
            let (destination, existed) = resolve_destination(destination_path, *conflict)?;
            transfer(source_path, &destination, existed, move_entry)?;
            if create_undo && !existed {
                Ok(Some(FileUndoReceipt {
                    original: mutation.clone(),
                    inverse: FileMutation::Move {
                        source_path: destination.clone(),
                        destination_path: source_path.clone(),
                        conflict: ConflictPolicy::Fail,
                    },
                    guard: snapshot(&destination)?,
                    trash_item: None,
                }))
            } else {
                Ok(None)
            }
        }
        FileMutation::Rename {
            source_path,
            destination_path,
            conflict,
        } => {
            if !same_parent(source_path, destination_path) {
                return Err(FileOpError::new(
                    "EXDEV",
                    format!(
                        "改名要求源与目标同目录: {} → {}",
                        source_path.display(),
                        destination_path.display()
                    ),
                ));
            }
            let case_only = is_windows_case_only_rename(source_path, destination_path);
            // 只改大小写时「目标已存在」是假象，跳过检查与删除。
            let (destination, existed) = if case_only {
                (destination_path.clone(), false)
            } else {
                resolve_destination(destination_path, *conflict)?
            };
            transfer(source_path, &destination, existed, platform::rename_entry)?;
            if create_undo && !existed {
                Ok(Some(FileUndoReceipt {
                    original: mutation.clone(),
                    inverse: FileMutation::Rename {
                        source_path: destination.clone(),
                        destination_path: source_path.clone(),
                        conflict: ConflictPolicy::Fail,
                    },
                    guard: snapshot(&destination)?,
                    trash_item: None,
                }))
            } else {
                Ok(None)
            }
        }
        FileMutation::Delete { source_path } => {
            remove_at(source_path)?;
            Ok(None)
        }
        FileMutation::Trash { source_path } => {
            // 先取守卫再扔：扔完原路径就没了，取不到快照。
            let guard = snapshot(source_path)?;
            let item = backend.trash(source_path)?;
            if create_undo && backend.supports_restore() {
                Ok(Some(FileUndoReceipt {
                    original: mutation.clone(),
                    inverse: mutation.clone(),
                    guard,
                    trash_item: Some(item),
                }))
            } else {
                Ok(None)
            }
        }
        FileMutation::CreateDirectory { destination_path } => {
            let (destination, _) = resolve_destination(destination_path, ConflictPolicy::Fail)?;
            platform::create_directory(&destination)?;
            if create_undo {
                Ok(Some(FileUndoReceipt {
                    original: mutation.clone(),
                    inverse: FileMutation::Delete {
                        source_path: destination.clone(),
                    },
                    guard: snapshot(&destination)?,
                    trash_item: None,
                }))
            } else {
                Ok(None)
            }
        }
    }
}

/// 撤销一条回执。对应 neoview `PlatformFileMutationProvider.undo`。
///
/// 顺序很重要：**先校验守卫再动手**。先删后校验等于把「撤销」做成「无条件删除」。
pub fn undo_mutation(receipt: &FileUndoReceipt, backend: &dyn TrashBackend) -> FileOpResult<()> {
    if let Some(item) = &receipt.trash_item {
        if !backend.supports_restore() {
            return Err(FileOpError::unsupported("这个平台上没有程序化的回收站恢复"));
        }
        let original = receipt
            .original
            .source_path()
            .ok_or_else(|| FileOpError::unsupported("回收站回执缺少原路径"))?;
        if path_exists(original)? {
            return Err(FileOpError::stale(original));
        }
        return backend.restore(item);
    }

    let current = snapshot(&receipt.guard.path)?;
    if !same_guard(&current, &receipt.guard) {
        return Err(FileOpError::stale(&receipt.guard.path));
    }
    execute_mutation(&receipt.inverse, backend, false).map(|_| ())
}
