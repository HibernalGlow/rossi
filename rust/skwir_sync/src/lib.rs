//! Skwir's two settings overlays and one shared store, carried by Rossi v3.
//! The caller holds the Freya cloud lease. Re-read before applying a download
//! so edits made during a network round trip participate in the merge.
mod files;
mod schema;

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use anyhow::{Context, Result, ensure};
use files::Document;
use schema::{COLORS, LISTS, Record, SHARED_PREFS, Scope, identity, portable_item, preference};
use serde_json::{Value, json};

type Key = (Scope, String, String);
type Rows = BTreeMap<Key, Record>;

struct Paths {
    embedded: PathBuf,
    standalone: PathBuf,
    shared: PathBuf,
}

pub fn sync(dir: &Path, remote: Option<&str>) -> Result<Option<String>> {
    if !cfg!(any(target_os = "macos", target_os = "linux", windows)) {
        return Ok(remote.map(str::to_owned));
    }
    let freya = std::env::var_os("FREYA_HOME")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from)
        .or_else(|| dirs::home_dir().map(|p| p.join(".freya")))
        .context("missing Freya root")?;
    let paths = Paths {
        embedded: freya.join("projects/skwir"),
        standalone: dirs::config_dir()
            .context("missing config directory")?
            .join("skwir"),
        shared: dirs::data_dir()
            .context("missing data directory")?
            .join("skwir"),
    };
    reconcile(dir, paths, remote)
}

fn decode(raw: &str) -> Result<Rows> {
    let data: Value = serde_json::from_str(raw)?;
    ensure!(data["version"] == 1, "unsupported Skwir sync version");
    let mut rows = Rows::new();
    for item in data["records"].as_array().context("invalid Skwir block")? {
        let record: Record = serde_json::from_value(item.clone())?;
        record.validate()?;
        let key = (record.scope, record.key.clone(), record.id.clone());
        ensure!(rows.insert(key, record).is_none(), "duplicate Skwir record");
    }
    Ok(rows)
}

fn record(
    rows: &mut Rows,
    scope: Scope,
    key: &str,
    id: &str,
    value: Value,
    time: i64,
) -> Result<()> {
    let index = (scope, key.to_owned(), id.to_owned());
    let mut updated_at = time;
    if let Some(previous) = rows.get(&index) {
        if value == previous.value {
            return Ok(());
        }
        updated_at = updated_at.max(
            previous
                .updated_at
                .checked_add(1)
                .context("timestamp overflow")?,
        );
    }
    let row = Record {
        scope,
        key: key.into(),
        id: id.into(),
        value,
        updated_at,
    };
    row.validate()?;
    rows.insert(index, row);
    Ok(())
}

fn collect_settings(rows: &mut Rows, doc: &Document, scope: Scope) -> Result<()> {
    fn walk(table: &toml::Table, prefix: &str, out: &mut BTreeMap<String, Value>) -> Result<()> {
        for (name, value) in table {
            if name.contains('.') {
                continue;
            }
            let key = format!("{prefix}{name}");
            if preference(&key) {
                out.insert(key, serde_json::to_value(value)?);
            } else if let Some(sub) = value.as_table() {
                walk(sub, &format!("{key}."), out)?;
            }
        }
        Ok(())
    }
    let mut settings = BTreeMap::new();
    walk(&doc.table, "", &mut settings)?;
    if !doc.table.is_empty() {
        for row in rows.values().filter(|r| r.scope == scope) {
            settings.entry(row.key.clone()).or_insert(Value::Null);
        }
    }
    for (key, value) in settings {
        record(rows, scope, &key, "", value, doc.modified)?;
    }
    Ok(())
}

// Absence of a file/key is never evidence that someone cleared their pins.
// Only an explicitly saved collection can remove a previously observed item.
fn collect_data(rows: &mut Rows, doc: &Document, legacy: bool) -> Result<()> {
    // A rewrite of the old settings file must not give an obsolete pin
    // precedence over a removal already observed on another device.
    let timestamp = if legacy { 1 } else { doc.modified };
    for key in LISTS.into_iter().chain([COLORS]) {
        let Some(field) = doc.get(key) else { continue };
        let mut items = BTreeMap::new();
        let mut order = Vec::new();
        if key == COLORS {
            for (name, color) in field.as_table().context("invalid Skwir colors")? {
                items.insert(name.clone(), serde_json::to_value(color)?);
            }
        } else {
            for item in field.as_array().context("invalid Skwir list")? {
                let value = portable_item(key, serde_json::to_value(item)?);
                let id = identity(key, &value)?;
                items.entry(id).or_insert_with_key(|id| {
                    order.push(id.clone());
                    value
                });
            }
        }
        if !legacy {
            for row in rows
                .values()
                .filter(|r| r.scope == Scope::Shared && r.key == key && !r.id.is_empty())
            {
                items.entry(row.id.clone()).or_insert(Value::Null);
            }
        }
        // A newly created, empty collection has no ordering preference.
        // After a real removal, items still holds the observed tombstones.
        if key != COLORS && !items.is_empty() {
            items.insert(String::new(), json!(order));
        }
        for (id, value) in items {
            if legacy && rows.contains_key(&(Scope::Shared, key.into(), id.clone())) {
                continue;
            }
            record(rows, Scope::Shared, key, &id, value, timestamp)?;
        }
    }
    for key in SHARED_PREFS {
        if let Some(value) = doc.get(key)
            && (!legacy || !rows.contains_key(&(Scope::Shared, key.into(), String::new())))
        {
            record(
                rows,
                Scope::Shared,
                key,
                "",
                serde_json::to_value(value)?,
                timestamp,
            )?;
        }
    }
    Ok(())
}

fn merge(rows: &mut Rows, remote: Rows) {
    for (key, candidate) in remote {
        let wins = rows.get(&key).is_none_or(|old| {
            candidate.updated_at > old.updated_at
                || (candidate.updated_at == old.updated_at
                    && (!candidate.value.is_null(), candidate.value.to_string())
                        > (!old.value.is_null(), old.value.to_string()))
        });
        if wins {
            rows.insert(key, candidate);
        }
    }
}

fn apply_list(rows: &mut Rows, key: &str, doc: &mut Document) -> Result<()> {
    let mut values = BTreeMap::new();
    for row in rows.values().filter(|r| {
        r.scope == Scope::Shared && r.key == key && !r.id.is_empty() && !r.value.is_null()
    }) {
        values.insert(row.id.clone(), toml::Value::try_from(&row.value)?);
    }
    let Some(order) = rows.get_mut(&(Scope::Shared, key.into(), String::new())) else {
        ensure!(values.is_empty(), "missing Skwir order");
        return Ok(());
    };
    // Preserve local inode hints. They are meaningless on another device.
    if key == "favorites.items"
        && let Some(items) = doc.get(key).and_then(toml::Value::as_array)
    {
        for item in items {
            let id = identity(key, &serde_json::to_value(item)?)?;
            if let Some(target) = values.get_mut(&id).and_then(toml::Value::as_table_mut)
                && let Some(local) = item.as_table()
            {
                for (name, value) in local {
                    if name != "path" && name != "added_at" {
                        target.insert(name.clone(), value.clone());
                    }
                }
            }
        }
    }
    let mut seen = BTreeSet::new();
    let ids: Vec<_> = order
        .value
        .as_array()
        .context("missing Skwir order")?
        .iter()
        .filter_map(Value::as_str)
        .filter(|id| values.contains_key(*id))
        .chain(values.keys().map(String::as_str))
        .filter(|id| seen.insert(*id))
        .map(str::to_owned)
        .collect();
    order.value = json!(ids);
    let array = ids.iter().map(|id| values.remove(id).unwrap()).collect();
    doc.put(key, Some(toml::Value::Array(array)))
}

fn reconcile(dir: &Path, paths: Paths, remote: Option<&str>) -> Result<Option<String>> {
    let state = dir.join("skwir-v1.json");
    let previous = files::read(&state)?;
    let mut rows = previous
        .as_deref()
        .map(decode)
        .transpose()?
        .unwrap_or_default();
    let mut embedded = Document::load(paths.embedded.join("settings.toml"))?;
    let mut standalone = Document::load(paths.standalone.join("settings.toml"))?;
    let mut shared = Document::load(paths.shared.join("data.toml"))?;
    collect_settings(&mut rows, &embedded, Scope::Embedded)?;
    collect_settings(&mut rows, &standalone, Scope::Standalone)?;
    collect_data(&mut rows, &shared, false)?;
    // Older hosts kept a separate data overlay or wrote user keys alongside settings.
    let overlay = paths.embedded.join("data.toml");
    if overlay != shared.path {
        collect_data(&mut rows, &Document::load(overlay)?, true)?;
    }
    for doc in [&embedded, &standalone] {
        collect_data(&mut rows, doc, true)?;
    }
    if let Some(raw) = remote {
        merge(&mut rows, decode(raw)?);
    }
    if rows.is_empty() {
        return Ok(None);
    }

    let mut colors = toml::Table::new();
    let mut has_colors = false;
    for row in rows.values() {
        let doc = match row.scope {
            Scope::Embedded => &mut embedded,
            Scope::Standalone => &mut standalone,
            Scope::Shared if LISTS.contains(&row.key.as_str()) => continue,
            Scope::Shared if row.key == COLORS => {
                has_colors = true;
                if !row.value.is_null() {
                    colors.insert(row.id.clone(), toml::Value::try_from(&row.value)?);
                }
                continue;
            }
            Scope::Shared => &mut shared,
        };
        let value = (!row.value.is_null())
            .then(|| toml::Value::try_from(&row.value))
            .transpose()?;
        doc.put(&row.key, value)?;
    }
    if has_colors {
        shared.put(COLORS, Some(toml::Value::Table(colors)))?;
    }
    for key in LISTS {
        apply_list(&mut rows, key, &mut shared)?;
    }

    let updated = rows.values().map(|r| r.updated_at).max().unwrap();
    let data =
        json!({"version": 1, "updatedAt": updated, "records": rows.values().collect::<Vec<_>>()});
    let result = serde_json::to_string(&data)?;
    for doc in [&shared, &embedded, &standalone] {
        doc.save()?;
    }
    files::publish(&state, &result, previous.as_deref())?;
    Ok(Some(result))
}

#[cfg(test)]
mod tests;
