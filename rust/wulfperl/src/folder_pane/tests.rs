use super::*;

fn p(s: &str) -> PathBuf {
    PathBuf::from(s)
}

fn options(sort_order: SortOrder, show_hidden_files: bool) -> FolderPaneListingOptions {
    FolderPaneListingOptions {
        sort_order,
        show_hidden_files,
    }
}

#[cfg(windows)]
#[test]
fn active_virtual_folder_maps_to_parent() {
    assert_eq!(
        active_filesystem_folder(Path::new(r"C:\books\vol.zip")),
        Some(p(r"C:\books"))
    );
    assert_eq!(
        active_filesystem_folder(Path::new(r"D:\docs\scan.pdf")),
        Some(p(r"D:\docs"))
    );
}

#[cfg(windows)]
#[test]
fn sync_to_active_expands_minimum_ancestor_chain() {
    let mut state = FolderPaneState::default();
    state.sync_to_active(
        Some(Path::new(r"C:\a\b\c")),
        options(SortOrder::NameAsc, false),
    );
    let root_key = key_for(Path::new(r"C:\"));
    let a_key = key_for(Path::new(r"C:\a"));
    let b_key = key_for(Path::new(r"C:\a\b"));
    let c_key = key_for(Path::new(r"C:\a\b\c"));
    assert!(state.auto_expanded.contains(&root_key));
    assert!(state.auto_expanded.contains(&a_key));
    assert!(state.auto_expanded.contains(&b_key));
    assert!(!state.auto_expanded.contains(&c_key));
    assert_eq!(state.active_path(), Some(Path::new(r"C:\a\b\c")));
}

#[cfg(windows)]
#[test]
fn auto_branch_is_replaced_but_user_expansion_persists() {
    let mut state = FolderPaneState::default();
    state.sync_to_active(
        Some(Path::new(r"C:\a\b")),
        options(SortOrder::NameAsc, false),
    );
    state.user_expanded.insert(key_for(Path::new(r"C:\manual")));
    state.ensure_node(p(r"C:\manual"));
    state.sync_to_active(
        Some(Path::new(r"C:\x\y")),
        options(SortOrder::NameAsc, false),
    );
    assert!(!state.auto_expanded.contains(&key_for(Path::new(r"C:\a"))));
    assert!(state.auto_expanded.contains(&key_for(Path::new(r"C:\x"))));
    assert!(
        state
            .user_expanded
            .contains(&key_for(Path::new(r"C:\manual")))
    );
}

#[cfg(windows)]
#[test]
fn cursor_nav_target_only_when_cursor_moved_off_active() {
    let mut state = FolderPaneState::default();
    state.sync_to_active(
        Some(Path::new(r"C:\a\b")),
        options(SortOrder::NameAsc, false),
    );
    // 開いた直後はカーソル = アクティブなので移動先なし (= 単に閉じる)。
    assert_eq!(state.cursor_nav_target_if_moved(), None);
    // カーソルを別フォルダへ動かすと、その移動先を返す (= Enter 相当で移動)。
    state.cursor_path = Some(p(r"C:\a\c"));
    assert_eq!(state.cursor_nav_target_if_moved(), Some(p(r"C:\a\c")));
}

#[cfg(windows)]
#[test]
fn sort_change_preserves_expansion_cursor_and_visible_children_until_refresh() {
    let mut state = FolderPaneState::default();
    state.sync_to_active(
        Some(Path::new(r"C:\a\b")),
        options(SortOrder::NameAsc, false),
    );
    // ユーザーが現在地と無関係な枝を手動展開している状態を作る。
    state.user_expanded.insert(key_for(Path::new(r"C:\manual")));
    state.ensure_node(p(r"C:\manual"));
    state.cursor_path = Some(p(r"C:\manual"));
    state.scroll_to_cursor = false;
    let manual_key = key_for(Path::new(r"C:\manual"));
    state.nodes.get_mut(&manual_key).unwrap().children = vec![p(r"C:\manual\old")];
    state.nodes.get_mut(&manual_key).unwrap().loaded = true;

    // ソート順を変更すると作り直しが走る (active は同じ C:\a\b)。
    state.sync_to_active(
        Some(Path::new(r"C:\a\b")),
        options(SortOrder::DateDesc, false),
    );

    assert!(state.user_expanded.contains(&manual_key));
    assert_eq!(state.cursor_path.as_deref(), Some(Path::new(r"C:\manual")));
    assert_eq!(
        state.nodes.get(&manual_key).unwrap().children,
        vec![p(r"C:\manual\old")]
    );
    // 現在地までの祖先チェーンは再構築される。
    assert!(state.auto_expanded.contains(&key_for(Path::new(r"C:\a"))));
    assert!(!state.scroll_to_cursor);
    assert!(state.pending.iter().any(|pending| {
        pending.key == manual_key && pending.apply == FolderPaneScanApply::RefreshPreservingChildren
    }));
}

#[cfg(windows)]
#[test]
fn collapse_auto_expanded_branch_hides_it_until_active_changes() {
    let mut state = FolderPaneState::default();
    state.sync_to_active(
        Some(Path::new(r"C:\a\b")),
        options(SortOrder::NameAsc, false),
    );
    state.cursor_path = Some(p(r"C:\a"));
    state.collapse_cursor();
    assert!(state.user_collapsed.contains(&key_for(Path::new(r"C:\a"))));
    assert!(!state.is_expanded_key(&key_for(Path::new(r"C:\a"))));
    state.sync_to_active(
        Some(Path::new(r"C:\a\c")),
        options(SortOrder::NameAsc, false),
    );
    assert!(!state.user_collapsed.contains(&key_for(Path::new(r"C:\a"))));
    assert!(state.is_expanded_key(&key_for(Path::new(r"C:\a"))));
}

#[cfg(windows)]
#[test]
fn hidden_visibility_change_preserves_manual_expansion_and_cursor() {
    let mut state = FolderPaneState::default();
    state.sync_to_active(
        Some(Path::new(r"C:\a\b")),
        options(SortOrder::NameAsc, false),
    );
    state.user_expanded.insert(key_for(Path::new(r"C:\manual")));
    state.ensure_node(p(r"C:\manual"));
    state.cursor_path = Some(p(r"C:\manual"));
    state.scroll_to_cursor = false;

    state.sync_to_active(
        Some(Path::new(r"C:\a\b")),
        options(SortOrder::NameAsc, true),
    );

    assert!(state.listing_options.show_hidden_files);
    assert!(
        state
            .user_expanded
            .contains(&key_for(Path::new(r"C:\manual")))
    );
    assert!(state.auto_expanded.contains(&key_for(Path::new(r"C:\a"))));
    assert!(!state.scroll_to_cursor);
    assert_eq!(state.cursor_path.as_deref(), Some(Path::new(r"C:\manual")));
}

#[cfg(windows)]
#[test]
fn refresh_failure_keeps_previous_children_and_marks_error() {
    let mut state = FolderPaneState::default();
    state.cancel_pending();
    state.listing_options = options(SortOrder::DateDesc, false);
    let root = p(r"C:\library");
    let old = p(r"C:\library\old");
    let key = key_for(&root);
    state.selected_drive = Some(root.clone());
    state.nodes.insert(
        key.clone(),
        FolderPaneNode {
            path: root,
            children: vec![old.clone()],
            loaded: true,
            resolved_options: Some(options(SortOrder::NameAsc, false)),
            loading: true,
            error: None,
        },
    );
    let (tx, rx) = mpsc::channel();
    tx.send(Err("refresh failed".to_string())).unwrap();
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: options(SortOrder::DateDesc, false),
    });

    assert!(state.poll_pending());
    let node = state.nodes.get(&key).unwrap();
    assert_eq!(node.children, vec![old]);
    assert!(node.loaded);
    assert!(!node.loading);
    assert_eq!(node.error.as_deref(), Some("refresh failed"));
    assert_eq!(
        node.resolved_options,
        Some(options(SortOrder::DateDesc, false))
    );
    state.ensure_scan(Path::new(r"C:\library"), FolderPaneScanApply::Populate);
    assert!(
        state.pending.is_empty(),
        "a terminal refresh failure must not trigger an automatic per-frame retry"
    );
}

#[cfg(windows)]
#[test]
fn collapsed_loaded_branch_refreshes_with_current_options_when_reexpanded() {
    let mut state = FolderPaneState::default();
    state.cancel_pending();
    let root = p(r"C:\library");
    let old = root.join("old");
    let current = root.join("current");
    let key = key_for(&root);
    let previous = options(SortOrder::NameAsc, false);
    let next = options(SortOrder::Numeric, true);
    state.selected_drive = Some(p(r"C:\"));
    state.cursor_path = Some(root.clone());
    state.user_expanded.insert(key.clone());
    state.nodes.insert(
        key.clone(),
        FolderPaneNode {
            path: root.clone(),
            children: vec![old.clone()],
            loaded: true,
            resolved_options: Some(previous),
            loading: false,
            error: None,
        },
    );

    state.collapse_cursor();
    state.sync_to_active(None, next);
    assert!(state.pending.iter().all(|pending| pending.key != key));
    assert_eq!(state.nodes.get(&key).unwrap().children, vec![old]);

    state.expand_cursor();
    let pending = state
        .pending
        .iter()
        .find(|pending| pending.key == key)
        .expect("re-expanded branch must request its current listing options");
    assert_eq!(
        pending.apply,
        FolderPaneScanApply::RefreshPreservingChildren
    );
    assert_eq!(pending.listing_options, next);
    assert_eq!(
        state.nodes.get(&key).unwrap().children,
        vec![root.join("old")]
    );

    state.cancel_pending();
    state.nodes.get_mut(&key).unwrap().loading = true;
    let (tx, rx) = mpsc::channel();
    tx.send(Ok(vec![current.clone()])).unwrap();
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: next,
    });

    assert!(state.poll_pending());
    let node = state.nodes.get(&key).unwrap();
    assert_eq!(node.children, vec![current]);
    assert_eq!(node.resolved_options, Some(next));
    assert!(node.error.is_none());
}

#[test]
fn only_latest_private_receiver_can_replace_children_after_rapid_option_changes() {
    let mut state = FolderPaneState::default();
    state.cancel_pending();
    let root = state.selected_drive.clone().expect("test drive");
    let key = key_for(&root);
    let old = root.join("old");
    state.nodes.insert(
        key.clone(),
        FolderPaneNode {
            path: root.clone(),
            children: vec![old.clone()],
            loaded: true,
            resolved_options: Some(options(SortOrder::NameAsc, false)),
            loading: true,
            error: None,
        },
    );
    state.user_expanded.insert(key.clone());

    let (tx_a, rx_a) = mpsc::channel();
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx: rx_a,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: options(SortOrder::NameAsc, false),
    });
    state.sync_to_active(None, options(SortOrder::NameDesc, false));
    assert!(tx_a.send(Ok(vec![root.join("stale-a")])).is_err());

    state.cancel_pending();
    let (tx_b, rx_b) = mpsc::channel();
    state.nodes.get_mut(&key).unwrap().loading = true;
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx: rx_b,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: options(SortOrder::NameDesc, false),
    });
    state.sync_to_active(None, options(SortOrder::Numeric, false));
    assert!(tx_b.send(Ok(vec![root.join("stale-b")])).is_err());

    state.cancel_pending();
    let (tx_c, rx_c) = mpsc::channel();
    state.nodes.get_mut(&key).unwrap().loading = true;
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx: rx_c,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: options(SortOrder::Numeric, false),
    });
    let latest = root.join("latest-c");
    tx_c.send(Ok(vec![latest.clone()])).unwrap();

    assert!(state.poll_pending());
    assert_eq!(state.nodes.get(&key).unwrap().children, vec![latest]);
    assert!(!state.has_pending());
}

#[cfg(windows)]
#[test]
fn successful_refresh_repairs_a_disappeared_cursor_without_opening_a_folder() {
    let mut state = FolderPaneState::default();
    state.cancel_pending();
    let root = p(r"C:\Library");
    let active = p(r"c:\library\active");
    let cursor = p(r"c:\LIBRARY\removed\deep");
    let key = key_for(&root);
    state.selected_drive = Some(root.clone());
    state.active_path = Some(active.clone());
    state.cursor_path = Some(cursor);
    state.user_expanded.insert(key.clone());
    state.nodes.insert(
        key.clone(),
        FolderPaneNode {
            path: root,
            children: vec![active.clone()],
            loaded: true,
            resolved_options: Some(options(SortOrder::NameAsc, false)),
            loading: true,
            error: None,
        },
    );
    state.nodes.insert(
        key_for(&active),
        FolderPaneNode::placeholder(active.clone()),
    );
    let (tx, rx) = mpsc::channel();
    tx.send(Ok(vec![active.clone()])).unwrap();
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: options(SortOrder::NameAsc, false),
    });

    assert!(state.poll_pending());
    assert_eq!(state.cursor_path.as_deref(), Some(active.as_path()));
    assert!(state.scroll_to_cursor);
    assert_eq!(state.cursor_nav_target_if_moved(), None);
}

#[cfg(windows)]
#[test]
fn explicit_reload_still_resets_expansion_before_rebuilding_active_chain() {
    let mut state = FolderPaneState::default();
    state.sync_to_active(
        Some(Path::new(r"C:\active\child")),
        options(SortOrder::NameAsc, false),
    );
    state.user_expanded.insert(key_for(Path::new(r"C:\manual")));
    state.ensure_node(p(r"C:\manual"));

    state.reload_for_active(
        Some(Path::new(r"C:\active\child")),
        options(SortOrder::DateAsc, true),
    );

    assert!(state.user_expanded.is_empty());
    assert!(state.user_collapsed.is_empty());
    assert!(
        state
            .auto_expanded
            .contains(&key_for(Path::new(r"C:\active")))
    );
    assert_eq!(
        state.cursor_path.as_deref(),
        Some(Path::new(r"C:\active\child"))
    );
    assert_eq!(state.listing_options, options(SortOrder::DateAsc, true));
}

#[cfg(windows)]
#[test]
fn keyboard_moves_visible_rows_and_enter_opens_cursor() {
    let mut state = FolderPaneState::default();
    let root = p(r"C:\");
    let a = p(r"C:\a");
    let b = p(r"C:\b");
    state.selected_drive = Some(root.clone());
    state.nodes.insert(
        key_for(&root),
        FolderPaneNode {
            path: root.clone(),
            children: vec![a.clone(), b.clone()],
            loaded: true,
            resolved_options: Some(options(SortOrder::NameAsc, false)),
            loading: false,
            error: None,
        },
    );
    state
        .nodes
        .insert(key_for(&a), FolderPaneNode::placeholder(a.clone()));
    state
        .nodes
        .insert(key_for(&b), FolderPaneNode::placeholder(b.clone()));
    state.user_expanded.insert(key_for(&root));
    state.cursor_path = Some(root);
    state.handle_tree_key(FolderPaneTreeKey::Down);
    assert_eq!(state.cursor_path.as_deref(), Some(a.as_path()));
    let command = state.handle_tree_key(FolderPaneTreeKey::Enter);
    assert_eq!(command, Some(FolderPaneCommand::Open(a)));
}

#[cfg(not(windows))]
#[test]
fn unix_active_virtual_folder_maps_to_parent() {
    assert_eq!(
        active_filesystem_folder(Path::new("/books/vol.zip")),
        Some(p("/books"))
    );
    assert_eq!(
        active_filesystem_folder(Path::new("/docs/scan.pdf")),
        Some(p("/docs"))
    );
}

#[cfg(not(windows))]
#[test]
fn unix_sync_to_active_expands_minimum_ancestor_chain() {
    let mut state = FolderPaneState::default();
    state.selected_drive = Some(p("/"));
    state.sync_to_active(
        Some(Path::new("/a/b/c")),
        options(SortOrder::NameAsc, false),
    );
    let root_key = key_for(Path::new("/"));
    let a_key = key_for(Path::new("/a"));
    let b_key = key_for(Path::new("/a/b"));
    let c_key = key_for(Path::new("/a/b/c"));
    assert!(state.auto_expanded.contains(&root_key));
    assert!(state.auto_expanded.contains(&a_key));
    assert!(state.auto_expanded.contains(&b_key));
    assert!(!state.auto_expanded.contains(&c_key));
    assert_eq!(state.active_path(), Some(Path::new("/a/b/c")));
}

#[cfg(not(windows))]
#[test]
fn unix_auto_branch_is_replaced_but_user_expansion_persists() {
    let mut state = FolderPaneState::default();
    state.selected_drive = Some(p("/"));
    state.sync_to_active(Some(Path::new("/a/b")), options(SortOrder::NameAsc, false));
    state.user_expanded.insert(key_for(Path::new("/manual")));
    state.ensure_node(p("/manual"));
    state.sync_to_active(Some(Path::new("/x/y")), options(SortOrder::NameAsc, false));
    assert!(!state.auto_expanded.contains(&key_for(Path::new("/a"))));
    assert!(state.auto_expanded.contains(&key_for(Path::new("/x"))));
    assert!(state.user_expanded.contains(&key_for(Path::new("/manual"))));
}

#[cfg(not(windows))]
#[test]
fn unix_cursor_nav_target_only_when_cursor_moved_off_active() {
    let mut state = FolderPaneState::default();
    state.selected_drive = Some(p("/"));
    state.sync_to_active(Some(Path::new("/a/b")), options(SortOrder::NameAsc, false));
    assert_eq!(state.cursor_nav_target_if_moved(), None);
    state.cursor_path = Some(p("/a/c"));
    assert_eq!(state.cursor_nav_target_if_moved(), Some(p("/a/c")));
}

#[cfg(not(windows))]
#[test]
fn unix_sort_change_preserves_expansion_cursor_and_visible_children_until_refresh() {
    let mut state = FolderPaneState::default();
    state.selected_drive = Some(p("/"));
    state.sync_to_active(Some(Path::new("/a/b")), options(SortOrder::NameAsc, false));
    state.user_expanded.insert(key_for(Path::new("/manual")));
    state.ensure_node(p("/manual"));
    state.cursor_path = Some(p("/manual"));
    state.scroll_to_cursor = false;
    let manual_key = key_for(Path::new("/manual"));
    state.nodes.get_mut(&manual_key).unwrap().children = vec![p("/manual/old")];
    state.nodes.get_mut(&manual_key).unwrap().loaded = true;

    state.sync_to_active(Some(Path::new("/a/b")), options(SortOrder::DateDesc, false));

    assert!(state.user_expanded.contains(&manual_key));
    assert_eq!(state.cursor_path.as_deref(), Some(Path::new("/manual")));
    assert_eq!(
        state.nodes.get(&manual_key).unwrap().children,
        vec![p("/manual/old")]
    );
    assert!(state.auto_expanded.contains(&key_for(Path::new("/a"))));
    assert!(!state.scroll_to_cursor);
    assert!(state.pending.iter().any(|pending| {
        pending.key == manual_key && pending.apply == FolderPaneScanApply::RefreshPreservingChildren
    }));
}

#[cfg(not(windows))]
#[test]
fn unix_collapse_auto_expanded_branch_hides_it_until_active_changes() {
    let mut state = FolderPaneState::default();
    state.selected_drive = Some(p("/"));
    state.sync_to_active(Some(Path::new("/a/b")), options(SortOrder::NameAsc, false));
    state.cursor_path = Some(p("/a"));
    state.collapse_cursor();
    assert!(state.user_collapsed.contains(&key_for(Path::new("/a"))));
    assert!(!state.is_expanded_key(&key_for(Path::new("/a"))));
    state.sync_to_active(Some(Path::new("/a/c")), options(SortOrder::NameAsc, false));
    assert!(!state.user_collapsed.contains(&key_for(Path::new("/a"))));
    assert!(state.is_expanded_key(&key_for(Path::new("/a"))));
}

#[cfg(not(windows))]
#[test]
fn unix_hidden_visibility_change_preserves_manual_expansion_and_cursor() {
    let mut state = FolderPaneState::default();
    state.selected_drive = Some(p("/"));
    state.sync_to_active(Some(Path::new("/a/b")), options(SortOrder::NameAsc, false));
    state.user_expanded.insert(key_for(Path::new("/manual")));
    state.ensure_node(p("/manual"));
    state.cursor_path = Some(p("/manual"));
    state.scroll_to_cursor = false;

    state.sync_to_active(Some(Path::new("/a/b")), options(SortOrder::NameAsc, true));

    assert!(state.listing_options.show_hidden_files);
    assert!(state.user_expanded.contains(&key_for(Path::new("/manual"))));
    assert!(state.auto_expanded.contains(&key_for(Path::new("/a"))));
    assert!(!state.scroll_to_cursor);
    assert_eq!(state.cursor_path.as_deref(), Some(Path::new("/manual")));
}

#[cfg(not(windows))]
#[test]
fn unix_refresh_failure_keeps_previous_children_and_marks_error() {
    let mut state = FolderPaneState::default();
    state.cancel_pending();
    state.listing_options = options(SortOrder::DateDesc, false);
    let root = p("/library");
    let old = p("/library/old");
    let key = key_for(&root);
    state.selected_drive = Some(root.clone());
    state.nodes.insert(
        key.clone(),
        FolderPaneNode {
            path: root,
            children: vec![old.clone()],
            loaded: true,
            resolved_options: Some(options(SortOrder::NameAsc, false)),
            loading: true,
            error: None,
        },
    );
    let (tx, rx) = mpsc::channel();
    tx.send(Err("refresh failed".to_string())).unwrap();
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: options(SortOrder::DateDesc, false),
    });

    assert!(state.poll_pending());
    let node = state.nodes.get(&key).unwrap();
    assert_eq!(node.children, vec![old]);
    assert!(node.loaded);
    assert!(!node.loading);
    assert_eq!(node.error.as_deref(), Some("refresh failed"));
    assert_eq!(
        node.resolved_options,
        Some(options(SortOrder::DateDesc, false))
    );
    state.ensure_scan(Path::new("/library"), FolderPaneScanApply::Populate);
    assert!(
        state.pending.is_empty(),
        "a terminal refresh failure must not trigger an automatic per-frame retry"
    );
}

#[cfg(not(windows))]
#[test]
fn unix_collapsed_loaded_branch_refreshes_with_current_options_when_reexpanded() {
    let mut state = FolderPaneState::default();
    state.cancel_pending();
    let root = p("/library");
    let old = root.join("old");
    let current = root.join("current");
    let key = key_for(&root);
    let previous = options(SortOrder::NameAsc, false);
    let next = options(SortOrder::Numeric, true);
    state.selected_drive = Some(p("/"));
    state.cursor_path = Some(root.clone());
    state.user_expanded.insert(key.clone());
    state.nodes.insert(
        key.clone(),
        FolderPaneNode {
            path: root.clone(),
            children: vec![old.clone()],
            loaded: true,
            resolved_options: Some(previous),
            loading: false,
            error: None,
        },
    );

    state.collapse_cursor();
    state.sync_to_active(None, next);
    assert!(state.pending.iter().all(|pending| pending.key != key));
    assert_eq!(state.nodes.get(&key).unwrap().children, vec![old]);

    state.expand_cursor();
    let pending = state
        .pending
        .iter()
        .find(|pending| pending.key == key)
        .expect("re-expanded branch must request its current listing options");
    assert_eq!(
        pending.apply,
        FolderPaneScanApply::RefreshPreservingChildren
    );
    assert_eq!(pending.listing_options, next);
    assert_eq!(
        state.nodes.get(&key).unwrap().children,
        vec![root.join("old")]
    );

    state.cancel_pending();
    state.nodes.get_mut(&key).unwrap().loading = true;
    let (tx, rx) = mpsc::channel();
    tx.send(Ok(vec![current.clone()])).unwrap();
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: next,
    });

    assert!(state.poll_pending());
    let node = state.nodes.get(&key).unwrap();
    assert_eq!(node.children, vec![current]);
    assert_eq!(node.resolved_options, Some(next));
    assert!(node.error.is_none());
}

#[cfg(not(windows))]
#[test]
fn unix_successful_refresh_repairs_a_disappeared_cursor_without_opening_a_folder() {
    let mut state = FolderPaneState::default();
    state.cancel_pending();
    let root = p("/Library");
    let active = p("/Library/active");
    let cursor = p("/Library/removed/deep");
    let key = key_for(&root);
    state.selected_drive = Some(root.clone());
    state.active_path = Some(active.clone());
    state.cursor_path = Some(cursor);
    state.user_expanded.insert(key.clone());
    state.nodes.insert(
        key.clone(),
        FolderPaneNode {
            path: root,
            children: vec![active.clone()],
            loaded: true,
            resolved_options: Some(options(SortOrder::NameAsc, false)),
            loading: true,
            error: None,
        },
    );
    state.nodes.insert(
        key_for(&active),
        FolderPaneNode::placeholder(active.clone()),
    );
    let (tx, rx) = mpsc::channel();
    tx.send(Ok(vec![active.clone()])).unwrap();
    state.pending.push(FolderPaneScanPending {
        key: key.clone(),
        cancel: Arc::new(AtomicBool::new(false)),
        rx,
        apply: FolderPaneScanApply::RefreshPreservingChildren,
        listing_options: options(SortOrder::NameAsc, false),
    });

    assert!(state.poll_pending());
    assert_eq!(state.cursor_path.as_deref(), Some(active.as_path()));
    assert!(state.scroll_to_cursor);
    assert_eq!(state.cursor_nav_target_if_moved(), None);
}

#[cfg(not(windows))]
#[test]
fn unix_explicit_reload_still_resets_expansion_before_rebuilding_active_chain() {
    let mut state = FolderPaneState::default();
    state.selected_drive = Some(p("/"));
    state.sync_to_active(
        Some(Path::new("/active/child")),
        options(SortOrder::NameAsc, false),
    );
    state.user_expanded.insert(key_for(Path::new("/manual")));
    state.ensure_node(p("/manual"));

    state.reload_for_active(
        Some(Path::new("/active/child")),
        options(SortOrder::DateAsc, true),
    );

    assert!(state.user_expanded.is_empty());
    assert!(state.user_collapsed.is_empty());
    assert!(state.auto_expanded.contains(&key_for(Path::new("/active"))));
    assert_eq!(
        state.cursor_path.as_deref(),
        Some(Path::new("/active/child"))
    );
    assert_eq!(state.listing_options, options(SortOrder::DateAsc, true));
}

#[cfg(not(windows))]
#[test]
fn unix_keyboard_moves_visible_rows_and_enter_opens_cursor() {
    let mut state = FolderPaneState::default();
    let root = p("/");
    let a = p("/a");
    let b = p("/b");
    state.selected_drive = Some(root.clone());
    state.nodes.insert(
        key_for(&root),
        FolderPaneNode {
            path: root.clone(),
            children: vec![a.clone(), b.clone()],
            loaded: true,
            resolved_options: Some(options(SortOrder::NameAsc, false)),
            loading: false,
            error: None,
        },
    );
    state
        .nodes
        .insert(key_for(&a), FolderPaneNode::placeholder(a.clone()));
    state
        .nodes
        .insert(key_for(&b), FolderPaneNode::placeholder(b.clone()));
    state.user_expanded.insert(key_for(&root));
    state.cursor_path = Some(root);
    state.handle_tree_key(FolderPaneTreeKey::Down);
    assert_eq!(state.cursor_path.as_deref(), Some(a.as_path()));
    let command = state.handle_tree_key(FolderPaneTreeKey::Enter);
    assert_eq!(command, Some(FolderPaneCommand::Open(a)));
}

#[test]
fn scan_real_subfolders_excludes_files_and_virtual_containers() {
    let tmp = tempfile::TempDir::new().expect("tempdir");
    std::fs::create_dir(tmp.path().join("b")).unwrap();
    std::fs::create_dir(tmp.path().join("a")).unwrap();
    std::fs::write(tmp.path().join("book.zip"), b"not a real tree folder").unwrap();
    std::fs::write(tmp.path().join("doc.pdf"), b"pdf").unwrap();
    let dirs = scan_real_subfolders(tmp.path(), SortOrder::NameAsc, false, None).unwrap();
    let labels: Vec<_> = dirs.iter().map(|path| folder_label(path)).collect();
    assert_eq!(labels, vec!["a", "b"]);
}

#[test]
fn scan_real_subfolders_excludes_portable_metadata_bundle_even_when_showing_hidden() {
    let tmp = tempfile::TempDir::new().expect("tempdir");
    std::fs::create_dir(tmp.path().join("visible")).unwrap();
    std::fs::create_dir(
        tmp.path()
            .join(crate::fs_entry::PORTABLE_METADATA_BUNDLE_DIRNAME),
    )
    .unwrap();
    let dirs = scan_real_subfolders(tmp.path(), SortOrder::NameAsc, true, None).unwrap();
    let labels: Vec<_> = dirs.iter().map(|path| folder_label(path)).collect();
    assert_eq!(labels, vec!["visible"]);
}

#[cfg(windows)]
#[test]
fn scan_real_subfolders_includes_windows_directory_symlink() {
    let tmp = tempfile::TempDir::new().expect("tempdir");
    let target = tmp.path().join("target");
    let link = tmp.path().join("link");
    std::fs::create_dir(&target).unwrap();
    if std::os::windows::fs::symlink_dir(&target, &link).is_err() {
        return;
    }

    let dirs = scan_real_subfolders(tmp.path(), SortOrder::NameAsc, false, None).unwrap();
    let labels: Vec<_> = dirs.iter().map(|path| folder_label(path)).collect();
    assert_eq!(labels, vec!["link", "target"]);
}
