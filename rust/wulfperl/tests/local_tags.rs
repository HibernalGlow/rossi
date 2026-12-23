#![cfg(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
))]
use std::{fs, sync::atomic::AtomicBool};
use wulfperl::{
    file_manager::{FileManagerState, search_entries},
    local_tags::*,
};

// Skwir 在同一进程中安装一套词典。这个集成测试独占自己的进程。
#[test]
fn dictionaries_reload_search_and_preserve_metadata() {
    let tmp = tempfile::tempdir().unwrap();
    let root = tmp.path();
    let first = root.join("personal.csv");
    let second = root.join("community.json");
    let file = root.join("cover.jpg");
    let folder = root.join("book");
    let sidecar = root.join(".ts/cover.jpg.json");
    fs::create_dir(&folder).unwrap();
    fs::create_dir(root.join(".ts")).unwrap();
    fs::write(&file, []).unwrap();
    let original = serde_json::json!({"description":"  photo notes  ", "misc":[1,2], "tags":[{"title":"blue_hair","color":"#abcdef","other":true}]});
    fs::write(&sidecar, original.to_string()).unwrap();
    fs::write(
        &first,
        "\u{feff}id,description,name\n1,蓝发,blue_hair\n2,错误,blue_hair\n",
    )
    .unwrap();
    let community = r#"[{"name":"Blue Hair","description":"蓝色头发"},{"tag":"red","label":"红"},{"tag":"scarlet","translation":"红"}]"#;
    fs::write(&second, community).unwrap();
    let paths = vec![first.display().to_string(), second.display().to_string()];
    assert!(enabled());
    assert_eq!(display(&file, false)[0].text, "blue_hair");
    assert_eq!(project(&file, false).unwrap()[0].text, "blue_hair");
    let (rev, errors) = configure(paths.clone(), "both");
    assert!(errors.is_empty(), "{errors:?}");
    assert!(edit(&first, "red", true).is_err());
    assert!(project(&first, false).is_none());
    assert!(project(&folder, true).unwrap().is_empty());
    assert!(!root.join(".ts/personal.csv.json").exists());
    assert_eq!(configure(paths.clone(), "both").0, rev);
    let tags = display(&file, false);
    assert_eq!(tags[0].text, "蓝发 · blue_hair");
    assert_eq!(tags[0].short, "蓝发");
    assert_eq!(resolve("蓝发"), ["blue_hair"]);
    assert_eq!(resolve("BLUE HAIR"), ["blue_hair"]);
    assert_eq!(resolve("红"), ["red", "scarlet"]);
    assert_eq!(resolve("蓝色头发"), ["蓝色头发"]);
    assert!(edit(&file, "红", true).is_err());
    assert!(edit(&file, "蓝发", true).is_err());
    let mut state = FileManagerState::new(Some(root.into())).unwrap();
    for query in ["蓝发", "#蓝发", "blue_hair"] {
        state.set_search_query(query);
        assert_eq!(state.entries().unwrap().len(), 1);
        let outcome = search_entries(&state.search_request(), &AtomicBool::new(false));
        assert_eq!(outcome.matched, 1);
        state.set_search_listing(outcome.into_listing());
        state.clear_search_listing();
    }
    configure(paths.iter().rev().cloned().collect(), "label");
    assert_eq!(display(&file, false)[0].text, "蓝色头发");
    configure(paths.clone(), "tag");
    assert_eq!(display(&file, false)[0].text, "blue_hair");
    fs::write(&first, "blue_hair,天蓝色\n").unwrap();
    let r = configure(paths.clone(), "label").0;
    assert_eq!(display(&file, false)[0].text, "天蓝色");
    fs::write(&first, "{broken").unwrap();
    let (same, errors) = configure(paths.clone(), "label");
    assert_eq!(errors.len(), 1);
    assert_eq!(same, r);
    assert_eq!(display(&file, false)[0].text, "天蓝色");
    fs::write(&first, r#"{"blue_hair":"蓝","other":null}"#).unwrap();
    assert!(configure(paths.clone(), "label").1.is_empty());
    assert_eq!(resolve("蓝"), ["blue_hair"]);
    let old = revision();
    edit(&file, "scarlet", true).unwrap();
    assert_ne!(old, revision());
    let json: serde_json::Value = serde_json::from_slice(&fs::read(&sidecar).unwrap()).unwrap();
    assert_eq!(json["tags"][1]["title"], "scarlet");
    edit(&file, "scarlet", false).unwrap();
    assert_eq!(
        serde_json::from_slice::<serde_json::Value>(&fs::read(&sidecar).unwrap()).unwrap(),
        original
    );
    assert_eq!(fs::read_to_string(second).unwrap(), community);
    edit(&folder, "unmapped", true).unwrap();
    assert!(folder.join(".ts/tsm.json").exists());
    assert_eq!(display(&folder, true)[0].text, "unmapped");
    let named = root.join("a [blue_hair].jpg");
    fs::write(&named, []).unwrap();
    let tag = display(&named, false).remove(0);
    assert!(!tag.in_sidecar);
    assert_eq!(tag.text, "蓝");
    assert!(edit(&named, "blue_hair", false).is_err());
    assert!(named.exists());
    // The sidecar itself may also be mounted as a JSON dictionary.
    let protected = root.join("protected.jpg");
    let protected_sidecar = root.join(".ts/protected.jpg.json");
    fs::write(&protected, []).unwrap();
    fs::write(&protected_sidecar, "{}").unwrap();
    let mut mounted = paths.clone();
    mounted.push(protected_sidecar.display().to_string());
    assert!(configure(mounted, "label").1.is_empty());
    assert!(edit(&protected, "red", true).is_err());
    assert!(project(&protected, false).is_none());
    assert!(project(&protected_sidecar, false).is_none());
    assert_eq!(fs::read_to_string(protected_sidecar).unwrap(), "{}");
    configure(paths, "label");
    fs::write(&sidecar, "{broken").unwrap();
    assert!(edit(&file, "red", true).is_err());
    assert_eq!(fs::read_to_string(&sidecar).unwrap(), "{broken");
    configure(vec![], "label");
    assert!(enabled());
    assert_eq!(resolve("蓝"), ["蓝"]);
    assert_eq!(display(&folder, true)[0].text, "unmapped");
    edit(&folder, "unmapped", false).unwrap();
    assert!(display(&folder, true).is_empty());

    // Namespaced Danbooru/EH tags: priority ordering, body fallback translation, and #tag search.
    let ns_file = root.join("doujin.avif");
    let ns_sidecar = root.join(".ts/doujin.avif.json");
    fs::write(&ns_file, []).unwrap();
    let ns_json = serde_json::json!({
        "tags": [
            {"title": "general:blue_hair"},
            {"title": "character:sailor_moon"},
            {"title": "eh:artist:tempo_gensui"},
            {"title": "eh:parody:sailor_moon"}
        ]
    });
    fs::write(&ns_sidecar, ns_json.to_string()).unwrap();
    fs::write(&first, "blue_hair,蓝发\nsailor_moon,水冰月\n").unwrap();
    configure(vec![first.display().to_string()], "both");
    let ns_tags = display(&ns_file, false);
    assert_eq!(
        ns_tags.iter().map(|t| t.raw.as_str()).collect::<Vec<_>>(),
        vec![
            "eh:artist:tempo_gensui",
            "eh:parody:sailor_moon",
            "character:sailor_moon",
            "general:blue_hair",
        ]
    );
    assert_eq!(ns_tags[3].text, "蓝发 · blue_hair");
    assert_eq!(ns_tags[3].short, "蓝发");
    assert_eq!(ns_tags[1].text, "水冰月 · sailor_moon");
    configure(vec![first.display().to_string()], "label");
    assert_eq!(display(&ns_file, false)[3].text, "蓝发");
    configure(vec![first.display().to_string()], "tag");
    assert_eq!(display(&ns_file, false)[3].text, "general:blue_hair");
    configure(vec![first.display().to_string()], "label");
    let mut ns_state = FileManagerState::new(Some(root.into())).unwrap();
    for query in ["#blue_hair", "#蓝发", "#general:blue_hair", "doujin #水冰月"] {
        ns_state.set_search_query(query);
        assert!(
            ns_state
                .entries()
                .unwrap()
                .iter()
                .any(|e| e.node.name == "doujin.avif"),
            "expected query {query:?} to match doujin.avif"
        );
    }
    ns_state.set_search_query("doujin -#蓝发");
    assert!(
        !ns_state
            .entries()
            .unwrap()
            .iter()
            .any(|e| e.node.name == "doujin.avif"),
        "expected exclude query to filter out doujin.avif"
    );

    // Directory-tree tag index: builds recursively, aggregates counts, and supports query filtering.
    let sub = root.join("nested_dir");
    fs::create_dir(&sub).unwrap();
    fs::create_dir(sub.join(".ts")).unwrap();
    let sub_file = sub.join("vol2.avif");
    fs::write(&sub_file, []).unwrap();
    fs::write(
        sub.join(".ts/vol2.avif.json"),
        serde_json::json!({
            "tags": [
                {"title": "general:blue_hair"},
                {"title": "eh:artist:tempo_gensui"}
            ]
        })
        .to_string(),
    )
    .unwrap();
    let summary = build_tag_index(root, 6, true).unwrap();
    assert!(summary.indexed_entries >= 2);
    assert!(summary.unique_tags >= 4);
    let artist_facet = summary
        .facets
        .iter()
        .find(|f| f.raw == "eh:artist:tempo_gensui")
        .unwrap();
    assert_eq!(artist_facet.count, 2);
    let filtered = query_tag_index(root, "蓝发", 20);
    assert!(
        filtered.facets.iter().any(|f| f.raw == "general:blue_hair"),
        "expected translated query to match general:blue_hair facet"
    );
    // `force = true` 应原子写出 TagSpaces 兼容的 `.ts/tsi.json`。
    assert_eq!(summary.source, "tsi");
    assert!(root.join(".ts/tsi.json").is_file());

    // 独立验证 TagSpaces `.ts/tsi.json` + `.ts/tsft.jsonl` 直接加载、子目录祖先命中与描述/全文搜索。
    let tsi_tmp = tempfile::tempdir().unwrap();
    let tsi_root = tsi_tmp.path();
    let tsi_sub = tsi_root.join("series");
    fs::create_dir_all(tsi_root.join(".ts")).unwrap();
    fs::create_dir_all(&tsi_sub).unwrap();
    let indexed_doc = tsi_sub.join("guide.md");
    fs::write(&indexed_doc, "ignored on disk").unwrap();
    let tsi_payload = serde_json::json!([
        {
            "name": "guide.md",
            "path": "series/guide.md",
            "isFile": true,
            "size": 15,
            "lmdt": 1700000000000u64,
            "tags": [{"title": "plain_tag", "type": "plain"}],
            "meta": {
                "tags": [{"title": "general:blue_hair", "type": "sidecar"}],
                "description": "限定画集说明文字"
            }
        }
    ]);
    fs::write(tsi_root.join(".ts/tsi.json"), tsi_payload.to_string()).unwrap();
    fs::write(
        tsi_root.join(".ts/tsft.jsonl"),
        format!(
            "{}\n",
            serde_json::json!({
                "path": "series/guide.md",
                "textContent": "星之海全文检索关键词"
            })
        ),
    )
    .unwrap();

    let loaded = build_tag_index(tsi_root, 6, false).unwrap();
    assert_eq!(loaded.source, "tsi");
    assert!(loaded.has_fulltext);
    assert_eq!(loaded.indexed_entries, 1);
    assert!(loaded.facets.iter().any(|f| f.raw == "general:blue_hair"));
    assert!(loaded.facets.iter().any(|f| f.raw == "plain_tag"));

    // 子目录也能向上命中祖先 `.ts/tsi.json`。
    let sub_loaded = build_tag_index(&tsi_sub, 6, false).unwrap();
    assert_eq!(sub_loaded.source, "tsi");
    assert!(sub_loaded.has_fulltext);
    assert_eq!(sub_loaded.indexed_entries, 1);

    // `append_search` 应同时命中 tsi.json 标签、meta.description 与 tsft.jsonl 全文。
    let mut hay = String::new();
    append_search(&mut hay, &indexed_doc, false);
    assert!(hay.contains("#general:blue_hair"), "missing tag in hay: {hay}");
    assert!(hay.contains("#蓝发"), "missing translated tag in hay: {hay}");
    assert!(hay.contains("限定画集说明文字"), "missing description in hay: {hay}");
    assert!(hay.contains("星之海全文检索关键词"), "missing tsft fulltext in hay: {hay}");
}
