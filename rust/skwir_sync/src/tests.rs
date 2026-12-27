use super::*;
use std::fs;
use tempfile::TempDir;

struct Device(TempDir);

impl Device {
    fn new() -> Self {
        Self(tempfile::tempdir().unwrap())
    }
    fn path(&self, file: &str) -> PathBuf {
        self.0.path().join(file)
    }
    fn write(&self, file: &str, text: &str) {
        let path = self.path(file);
        fs::create_dir_all(path.parent().unwrap()).unwrap();
        fs::write(path, text).unwrap();
    }
    fn doc(&self, file: &str) -> Value {
        serde_json::to_value(Document::load(self.path(file)).unwrap().table).unwrap()
    }
    fn run(&self, remote: Option<&str>) -> Result<Option<String>> {
        reconcile(
            &self.path("rossi/config/sync"),
            Paths {
                embedded: self.path("embedded"),
                standalone: self.path("native"),
                shared: self.path("native"),
            },
            remote,
        )
    }
    fn sync(&self, remote: Option<&str>) -> String {
        self.run(remote).unwrap().unwrap()
    }
}

const DATA: &str = "native/data.toml";
const EMBEDDED: &str = "embedded/settings.toml";
const STANDALONE: &str = "native/settings.toml";

#[test]
fn preserves_manual_data_and_host_boundaries_without_shipping_secrets() {
    let a = Device::new();
    let b = Device::new();
    assert!(b.run(None).unwrap().is_none());
    a.write(
        EMBEDDED,
        "ui.single_click=false\nui.grid_pack_folders=true\nui.session.window.width=829",
    );
    a.write(
        STANDALONE,
        r#"
ui.single_click=true
ui.session.view="grid"
ui.session.folders_last="local-only"
ui.folder_preview_names=[{name="cover.*"}]
plugins.tag-zh.enabled=true
favorites.mirror_tag="star"
tags.labels=[{path="local-only"}]
remote.password="local-only"
"#,
    );
    a.write(DATA, r#"
tags.pinned=["Zulu", "作者/甲", "A"]
tags.exclusive=["Progress"]
tags.colors."a.b"="orange"
query.saved=[{name="Keep",expr="tag:keep"}, {name="Preset",expr="tag:keep",preset=true}]
favorites.items=[{path="/media/book",added_at=12,dev="local-only",ino="42",unknown="local-only"}, {path={bytes=[47,255]},added_at=14}]
remote.remembered=["local-only"]
"#);
    let first = a.sync(None);
    assert!(!first.contains("local-only"));
    assert!(!first.contains("window"));
    assert_eq!(a.doc(DATA)["favorites"]["items"][0]["ino"], "42");
    assert_eq!(
        a.doc(DATA)["favorites"]["items"][0]["unknown"],
        "local-only"
    );
    b.write(
        STANDALONE,
        "ui.session.window.width=400\nremote.password='untouched'",
    );
    let second = b.sync(Some(&first));
    assert_eq!(first, second);
    assert_eq!(b.sync(None), second);
    assert_eq!(b.doc(STANDALONE)["ui"]["single_click"], true);
    assert_eq!(b.doc(EMBEDDED)["ui"]["single_click"], false);
    assert_eq!(b.doc(STANDALONE)["ui"]["session"]["window"]["width"], 400);
    assert_eq!(b.doc(STANDALONE)["remote"]["password"], "untouched");
    assert_eq!(b.doc(DATA)["tags"], a.doc(DATA)["tags"]);
    assert_eq!(b.doc(DATA)["query"], a.doc(DATA)["query"]);
    assert_eq!(
        b.doc(DATA)["favorites"]["items"][1]["path"]["bytes"],
        json!([47, 255])
    );
    assert!(b.doc(DATA)["favorites"]["items"][0].get("ino").is_none());
    assert!(!b.path("native/state.toml").exists());
    assert!(b.path("native/settings.toml.before-rossi-sync").exists());
}

#[test]
fn two_devices_union_then_delete_without_resurrection_or_timestamp_churn() {
    let a = Device::new();
    let b = Device::new();
    a.write(
        DATA,
        "tags.pinned=['A','B']\nfavorites.items=[{path='/a',added_at=1}]",
    );
    b.write(
        DATA,
        "tags.pinned=['b','C']\nfavorites.items=[{path='/b',added_at=2}]",
    );
    let left = a.sync(None);
    let right = b.sync(None);
    let merged = a.sync(Some(&right));
    assert_eq!(b.sync(Some(&left)), merged);
    assert_eq!(b.sync(Some(&merged)), merged);
    assert_eq!(a.doc(DATA)["tags"]["pinned"].as_array().unwrap().len(), 3);
    assert_eq!(
        a.doc(DATA)["favorites"]["items"].as_array().unwrap().len(),
        2
    );
    a.write(
        DATA,
        "tags.pinned=['C','B']\nfavorites.items=[{path='/b',added_at=2}]",
    );
    let removed = a.sync(Some(&merged));
    assert_eq!(b.sync(Some(&removed)), removed);
    assert_eq!(b.doc(DATA)["tags"]["pinned"], json!(["C", "B"]));
    assert_eq!(
        b.doc(DATA)["favorites"]["items"],
        json!([{"path":"/b","added_at":2}])
    );
    assert_eq!(b.sync(Some(&left)), removed);
    fs::remove_file(b.path(DATA)).unwrap();
    assert_eq!(b.sync(None), removed);
    assert_eq!(b.doc(DATA)["tags"]["pinned"], json!(["C", "B"]));
}

#[test]
fn imports_old_overlay_and_settings_once_without_modifying_sources() {
    let a = Device::new();
    let legacy = "tags.pinned=['legacy']\ntags.colors.'a.b'='blue'";
    a.write("embedded/data.toml", legacy);
    a.write(STANDALONE, "query.saved=[{name='old',expr='abc'}]");
    a.write(DATA, "tags.pinned=['new']");
    let first = a.sync(None);
    assert_eq!(a.doc(DATA)["tags"]["pinned"], json!(["new", "legacy"]));
    assert_eq!(a.doc(DATA)["query"]["saved"][0]["name"], "old");
    assert_eq!(a.sync(None), first);
    a.write(DATA, "tags.pinned=[]\nquery.saved=[]\ntags.colors={}");
    let empty = a.sync(Some(&first));
    assert_eq!(a.sync(None), empty);
    assert_eq!(a.doc(DATA)["tags"]["pinned"], json!([]));
    assert_eq!(
        fs::read_to_string(a.path("embedded/data.toml")).unwrap(),
        legacy
    );
}

#[test]
fn invalid_inputs_and_concurrent_edits_leave_manual_data_untouched() {
    let d = Device::new();
    d.write(DATA, "tags.pinned=['A']");
    let original = d.sync(None);
    let mut bad: Value = serde_json::from_str(&original).unwrap();
    bad["records"][0]["key"] = json!("remote.password");
    assert!(d.run(Some(&bad.to_string())).is_err());
    assert!(d.run(Some(r#"{"version":2,"records":[]}"#)).is_err());
    assert_eq!(d.sync(None), original);
    let mut old = Document::load(d.path(DATA)).unwrap();
    old.put("tags.pinned", Some(toml::Value::Array(vec![])))
        .unwrap();
    d.write(DATA, "tags.pinned=['late']");
    assert!(old.save().is_err());
    assert_eq!(d.doc(DATA)["tags"]["pinned"], json!(["late"]));
    for broken in ["tags.pinned=[", "tags.pinned=3", "query.saved=[{bad=1}]"] {
        d.write(DATA, broken);
        assert!(d.run(Some(&original)).is_err());
        assert_eq!(fs::read_to_string(d.path(DATA)).unwrap(), broken);
    }
}

#[test]
fn remembered_orders_and_saved_places_merge_by_location() {
    let a = Device::new();
    let b = Device::new();
    for (d, folder) in [(&a, "/a"), (&b, "/b")] {
        d.write(DATA, &format!(
            "core.orders=[{{at='{folder}',key='Name',ascending=true}}]\nquery.saved=[{{name='Search',expr='x',at='{folder}'}}]"
        ));
    }
    let merged = a.sync(Some(&b.sync(None)));
    assert_eq!(b.sync(Some(&merged)), merged);
    assert_eq!(b.doc(DATA)["core"]["orders"].as_array().unwrap().len(), 2);
    assert_eq!(b.doc(DATA)["query"]["saved"].as_array().unwrap().len(), 2);
}

#[test]
fn fresh_empty_lists_do_not_override_existing_manual_order() {
    let a = Device::new();
    let b = Device::new();
    a.write(DATA, "tags.pinned=['Z','M','A']");
    let first = a.sync(None);
    b.write(DATA, "tags.pinned=[]");
    assert!(b.run(None).unwrap().is_none());
    assert_eq!(b.sync(Some(&first)), first);
    assert_eq!(b.doc(DATA)["tags"]["pinned"], json!(["Z", "M", "A"]));
}

#[test]
fn stale_overlay_on_a_new_device_cannot_revive_removed_pins() {
    let a = Device::new();
    let b = Device::new();
    a.write(DATA, "tags.pinned=['old']");
    a.sync(None);
    a.write(DATA, "tags.pinned=[]");
    let removed = a.sync(None);
    b.write(EMBEDDED, "tags.pinned=['old','extra']");
    // Snapshot construction precedes the cloud read in Rossi.
    b.sync(None);
    let merged = b.sync(Some(&removed));
    assert_eq!(b.doc(DATA)["tags"]["pinned"], json!(["extra"]));
    assert_eq!(a.sync(Some(&merged)), merged);
}
