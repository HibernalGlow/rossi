use std::fs;
use std::io::{ErrorKind, Write};
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

use anyhow::{Context, Result, ensure};
use toml::{Table, Value};

// Skwir's settings reader rejects larger files, including merged data.
const FILE_LIMIT: usize = 16 << 20;

pub struct Document {
    pub path: PathBuf,
    original: Option<String>,
    pub table: Table,
    pub modified: i64,
}

pub fn read(path: &Path) -> Result<Option<String>> {
    match fs::read_to_string(path) {
        Ok(s) => Ok(Some(s)),
        Err(err) if err.kind() == ErrorKind::NotFound => Ok(None),
        Err(err) => Err(err).context("read Skwir file"),
    }
}

pub fn publish(path: &Path, contents: &str, expected: Option<&str>) -> Result<()> {
    if expected == Some(contents) {
        return Ok(());
    }
    let parent = path.parent().context("missing Skwir parent directory")?;
    fs::create_dir_all(parent)?;
    let mut temp = tempfile::NamedTempFile::new_in(parent)?;
    temp.write_all(contents.as_bytes())?;
    temp.as_file().sync_all()?;
    ensure!(
        read(path)?.as_deref() == expected,
        "Skwir changed during sync, retry"
    );
    if expected.is_some() {
        let meta = fs::symlink_metadata(path)?;
        ensure!(
            meta.is_file() && !meta.permissions().readonly(),
            "Skwir file not writable"
        );
        temp.persist(path)?;
    } else {
        temp.persist_noclobber(path)?;
    }
    Ok(())
}

impl Document {
    pub fn load(path: PathBuf) -> Result<Self> {
        let original = read(&path)?;
        ensure!(
            original.as_ref().is_none_or(|s| s.len() <= FILE_LIMIT),
            "Skwir file too large"
        );
        let table = original
            .as_deref()
            .unwrap_or_default()
            .parse::<Table>()
            .map_err(|_| anyhow::anyhow!("invalid Skwir TOML, original left intact"))?;
        let modified = if original.is_some() {
            fs::metadata(&path)?
                .modified()?
                .duration_since(UNIX_EPOCH)
                .unwrap_or_default()
                .as_millis()
                .max(1) as i64
        } else {
            1
        };
        Ok(Self {
            path,
            original,
            table,
            modified,
        })
    }

    pub fn get(&self, key: &str) -> Option<&Value> {
        let mut parts = key.split('.');
        let first = self.table.get(parts.next()?)?;
        parts.try_fold(first, |value, part| value.get(part))
    }

    pub fn put(&mut self, key: &str, value: Option<Value>) -> Result<()> {
        if value.as_ref() == self.get(key) {
            return Ok(());
        }
        let mut table = &mut self.table;
        let mut parts = key.split('.').peekable();
        while let Some(part) = parts.next() {
            if parts.peek().is_none() {
                if let Some(value) = value {
                    table.insert(part.into(), value);
                } else {
                    table.remove(part);
                }
                break;
            }
            table = table
                .entry(part)
                .or_insert_with(|| Value::Table(Table::new()))
                .as_table_mut()
                .context("conflicting Skwir setting")?;
        }
        Ok(())
    }

    pub fn save(&self) -> Result<()> {
        let original = self.original.as_deref();
        if self.table == original.unwrap_or_default().parse::<Table>()? {
            return Ok(());
        }
        let text = toml::to_string_pretty(&self.table)?;
        ensure!(text.len() <= FILE_LIMIT, "merged Skwir file too large");
        // Keep the pre-sync document (including comments) on this machine.
        if let Some(old) = original {
            let backup = self.path.with_extension("toml.before-rossi-sync");
            if !backup.try_exists()? {
                publish(&backup, old, None)?;
            }
        }
        publish(&self.path, &text, original)
    }
}
