//! Only these settings may cross the machine boundary, in either direction.
//! No settings document, arbitrary plugin table, command, or session is copied.
use anyhow::{Result, bail, ensure};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

#[derive(Clone, Copy, Debug, Eq, PartialEq, Ord, PartialOrd, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Scope {
    Embedded,
    Standalone,
    Shared,
}

pub const LISTS: [&str; 6] = [
    "tags.pinned",
    "tags.exclusive",
    "query.saved",
    "favorites.items",
    "core.orders",
    "core.chooser_orders",
];
pub const COLORS: &str = "tags.colors";
pub const SHARED_PREFS: [&str; 2] = ["ui.view_buttons", "reading.grammar_for"];

pub fn preference(key: &str) -> bool {
    match key.split('.').collect::<Vec<_>>().as_slice() {
        ["plugins" | "plugin_groups", id, "enabled"] => !id.is_empty(),
        ["notes", backend, "read" | "write"] => !backend.is_empty(),
        [
            "ui",
            "session",
            "sidebar_sections",
            "folded" | "hidden" | "order",
        ] => true,
        ["ui", "session", field] => matches!(
            *field,
            "view"
                | "zoom"
                | "row_zoom"
                | "sidebar_hidden"
                | "sidebar_width"
                | "quick_filters"
                | "properties_on"
                | "preview"
                | "preview_at"
                | "levels"
                | "column_widths"
                | "properties_folds"
                | "columns_width"
                | "preview_width"
                | "preview_height"
                | "split_share"
                | "properties_width_share"
                | "properties_height_share"
                | "members_width_share"
                | "members_height_share"
        ),
        ["ui", field] => {
            field.starts_with("grid_caption_")
                || matches!(
                    *field,
                    "theme"
                        | "colors_from"
                        | "desktop_colors"
                        | "font"
                        | "code_font"
                        | "fonts_from"
                        | "text_size"
                        | "files_text_size"
                        | "code_text_size"
                        | "background_opacity"
                        | "files_background_opacity"
                        | "preview_background_opacity"
                        | "cards"
                        | "title_bar"
                        | "icon_theme"
                        | "date_format"
                        | "grid_pack_folders"
                        | "grid_fill"
                        | "grid_hide_empty_captions"
                        | "swimlanes_show_paths"
                        | "swimlanes_scroll_names"
                        | "swimlanes_search_expand"
                        | "swimlanes_group_by_folder"
                        | "swimlanes_folder_merge_level"
                        | "swimlanes_card_style"
                        | "hidden_look"
                        | "drag_image"
                        | "view_buttons_shown"
                        | "up_button"
                        | "quick_filters"
                        | "narrow_folders"
                        | "single_tab"
                        | "single_click"
                        | "dialog_follows"
                        | "launch_opens"
                        | "tabs_at"
                        | "folders_reopen_everywhere"
                        | "folders"
                        | "folders_follow"
                        | "full_path"
                        | "activity_opens"
                        | "activity_unfold_ms"
                        | "notify_desktop"
                        | "keep_awake"
                        | "preview_header"
                        | "peek_header"
                        | "folder_preview_file"
                        | "folder_preview_names"
                )
        }
        ["reading", field] => matches!(
            *field,
            "continuous"
                | "drag_moves"
                | "text_continuous"
                | "width"
                | "printed_pages"
                | "contents_pinned"
                | "wrap_lines"
                | "diagram_colors"
                | "model_perspective"
                | "model_smooth"
                | "slideshow"
                | "read_ahead"
                | "languages"
                | "font"
                | "text_size"
        ),
        _ => matches!(
            key,
            "favorites.mirror_tag"
                | "favorites.mirror_tag_enabled"
                | "tags.shown"
                | "tags.sidebar"
                | "keyboard.bindings"
                | "query.remember_searches"
                | "core.preserve_attributes_on_copy"
                | "core.new_windows_keep_order"
                | "core.drop_asks"
                | "core.delete_asks"
                | "core.close_split"
                | "core.startup"
                | "core.folder_names"
                | "core.later_plugins"
                | "media.keep_playing"
                | "media.autoplay"
                | "media.continue"
                | "updates.tell"
        ),
    }
}

// Same identities as Skwir's same_tag, SavedQuery::key and PathArg. Never
// split a tag name at a dot or inspect a favorite's target on this device.
pub fn identity(key: &str, value: &Value) -> Result<String> {
    let id = match key {
        "tags.pinned" | "tags.exclusive" => value
            .as_str()
            .unwrap_or_default()
            .split('/')
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .collect::<Vec<_>>()
            .join("/")
            .chars()
            .flat_map(char::to_lowercase)
            .collect(),
        "core.orders" | "core.chooser_orders" => {
            ensure!(
                !value["at"].is_null()
                    && value["ascending"].is_boolean()
                    && !value["key"].is_null(),
                "invalid remembered order"
            );
            value["at"].to_string()
        }
        "query.saved" => {
            ensure!(
                value["name"].is_string() && value["expr"].is_string(),
                "invalid saved query"
            );
            let preset = value["preset"].as_bool().unwrap_or(false);
            json!([
                value["expr"],
                preset,
                if preset { &Value::Null } else { &value["at"] }
            ])
            .to_string()
        }
        "favorites.items" => {
            let path = &value["path"];
            ensure!(
                value.get("added_at").is_none_or(Value::is_i64),
                "invalid favorite date"
            );
            ensure!(
                path.as_str().is_some_and(|s| !s.is_empty())
                    || path.as_object().is_some_and(|m| m.len() == 1)
                        && path["bytes"].as_array().is_some_and(|b| !b.is_empty()
                            && b.iter().all(|v| v.as_u64().is_some_and(|n| n <= 255))),
                "invalid favorite path"
            );
            path.to_string()
        }
        _ => bail!("unknown Skwir list"),
    };
    ensure!(!id.is_empty(), "empty Skwir identity");
    Ok(id)
}

pub fn portable_item(key: &str, mut value: Value) -> Value {
    if key == "favorites.items"
        && let Some(map) = value.as_object_mut()
    {
        map.retain(|name, _| matches!(name.as_str(), "path" | "added_at"));
    }
    value
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Record {
    pub scope: Scope,
    pub key: String,
    pub id: String,
    pub updated_at: i64,
    // Explicit null is a deletion. A missing value is a malformed record.
    pub value: Value,
}

impl Record {
    pub fn validate(&self) -> Result<()> {
        let key = self.key.as_str();
        ensure!(self.updated_at > 0, "invalid Skwir timestamp");
        let value = &self.value;
        if self.scope != Scope::Shared {
            ensure!(
                preference(key) && self.id.is_empty(),
                "invalid Skwir preference"
            );
        } else if LISTS.contains(&key) {
            if self.id.is_empty() {
                ensure!(
                    value
                        .as_array()
                        .is_some_and(|a| a.iter().all(Value::is_string)),
                    "invalid Skwir order"
                );
            } else if !value.is_null() {
                ensure!(
                    identity(key, value)? == self.id && portable_item(key, value.clone()) == *value,
                    "invalid Skwir item"
                );
            }
        } else if key == COLORS {
            ensure!(
                !self.id.is_empty() && (value.is_string() || value.is_null()),
                "invalid Skwir color"
            );
        } else {
            ensure!(
                SHARED_PREFS.contains(&key) && self.id.is_empty(),
                "invalid shared preference"
            );
        }
        if !value.is_null() {
            toml::Value::try_from(value)?;
        }
        Ok(())
    }
}
