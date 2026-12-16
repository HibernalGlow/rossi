//! 用户数据 API：收藏 / 历史 / 文件夹 / 链接的 CRUD 与墓碑语义。

mod common;

use axum::http::StatusCode;
use breeze_server::app;
use serde_json::json;

#[tokio::test]
async fn favorites_crud_and_tombstone() {
    let state = common::state();
    let router = app(state);

    let created = common::put(
        &router,
        "/api/v1/favorites/bika:c1",
        json!({
            "source": "bika",
            "comicId": "c1",
            "title": "Favourite One",
            "description": "d",
            "updatedAt": 1,
            "deleted": 0
        }),
    )
    .await;
    assert_eq!(created.status, StatusCode::CREATED, "{}", created.text());
    assert_eq!(created.json()["item"]["title"], json!("Favourite One"));

    // 同名主键再写是更新
    let updated = common::put(
        &router,
        "/api/v1/favorites/bika:c1",
        json!({ "title": "Favourite Renamed", "updatedAt": 2 }),
    )
    .await;
    assert_eq!(updated.status, StatusCode::OK);
    assert_eq!(updated.json()["item"]["title"], json!("Favourite Renamed"));

    let list = common::get(&router, "/api/v1/favorites").await;
    assert_eq!(list.status, StatusCode::OK);
    assert_eq!(list.json()["items"].as_array().unwrap().len(), 1);

    let single = common::get(&router, "/api/v1/favorites/bika:c1").await;
    assert_eq!(single.status, StatusCode::OK);
    assert_eq!(single.json()["item"]["title"], json!("Favourite Renamed"));

    // 软删除：默认列表看不到，includeDeleted 能看到墓碑
    let deleted = common::delete(&router, "/api/v1/favorites/bika:c1").await;
    assert_eq!(deleted.status, StatusCode::OK);
    assert_eq!(deleted.json()["soft"], json!(true));
    assert_eq!(
        common::get(&router, "/api/v1/favorites").await.json()["items"]
            .as_array()
            .unwrap()
            .len(),
        0
    );
    let all = common::get(&router, "/api/v1/favorites?includeDeleted=true").await;
    let items = all.json()["items"].as_array().cloned().unwrap();
    assert_eq!(items.len(), 1);
    assert_eq!(items[0]["deleted"], json!(1));
    assert_eq!(items[0]["description"], json!(""));

    assert_eq!(
        common::delete(&router, "/api/v1/favorites/bika:c1")
            .await
            .status,
        StatusCode::NOT_FOUND
    );
}

#[tokio::test]
async fn histories_and_folders_and_links() {
    let state = common::state();
    let router = app(state);

    // 历史
    let history = common::put(
        &router,
        "/api/v1/histories/bika:c2",
        json!({
            "source": "bika",
            "comicId": "c2",
            "title": "History",
            "chapterId": "ch1",
            "chapterTitle": "Chapter 1",
            "pageIndex": 3,
            "lastReadAt": 10,
            "updatedAt": 10
        }),
    )
    .await;
    assert_eq!(history.status, StatusCode::CREATED, "{}", history.text());
    let histories = common::get(&router, "/api/v1/histories").await.json();
    assert_eq!(histories["items"][0]["pageIndex"], json!(3));

    // 文件夹（deletedAt 墓碑）
    let folder = common::put(
        &router,
        "/api/v1/folders/folder-1",
        json!({ "name": "Folder", "syncId": "s1", "updatedAt": 1 }),
    )
    .await;
    assert_eq!(folder.status, StatusCode::CREATED, "{}", folder.text());
    assert_eq!(folder.json()["item"]["name"], json!("Folder"));

    // 链接指向文件夹
    let link = common::put(
        &router,
        "/api/v1/links/link-1",
        json!({
            "comicUniqueKey": "bika:c2",
            "folderSyncId": "s1",
            "typeData": "{}",
            "versionVectorJson": "{}",
            "updatedAt": 1
        }),
    )
    .await;
    assert_eq!(link.status, StatusCode::CREATED, "{}", link.text());

    let links = common::get(&router, "/api/v1/links").await.json();
    assert_eq!(links["items"][0]["folderSyncId"], json!("s1"));

    // 文件夹墓碑
    let deleted = common::delete(&router, "/api/v1/folders/folder-1").await;
    assert_eq!(deleted.status, StatusCode::OK);
    assert_eq!(
        common::get(&router, "/api/v1/folders").await.json()["items"]
            .as_array()
            .unwrap()
            .len(),
        0
    );
    let all = common::get(&router, "/api/v1/folders?includeDeleted=true")
        .await
        .json();
    assert_eq!(all["items"].as_array().unwrap().len(), 1);
    assert!(all["items"][0]["deletedAt"].as_i64().unwrap_or_default() > 0);
}

#[tokio::test]
async fn read_chapters_delete_is_hard_and_unknown_columns_rejected() {
    let state = common::state();
    let router = app(state);

    let created = common::put(
        &router,
        "/api/v1/read-chapters/rc1",
        json!({ "source": "bika", "comicId": "c3", "chapterId": "ch1", "readAt": 5, "updatedAt": 5 }),
    )
    .await;
    assert_eq!(created.status, StatusCode::CREATED, "{}", created.text());

    let deleted = common::delete(&router, "/api/v1/read-chapters/rc1").await;
    assert_eq!(deleted.status, StatusCode::OK);
    assert_eq!(deleted.json()["soft"], json!(false));
    assert_eq!(
        common::get(&router, "/api/v1/read-chapters?includeDeleted=true")
            .await
            .json()["items"]
            .as_array()
            .unwrap()
            .len(),
        0
    );

    // 白名单校验
    let rejected = common::put(&router, "/api/v1/favorites/x", json!({ "notAColumn": 1 })).await;
    assert_eq!(rejected.status, StatusCode::BAD_REQUEST);
    assert!(
        rejected.json()["error"]["message"]
            .as_str()
            .unwrap()
            .contains("unknown column")
    );

    // 未知集合
    let unknown = common::get(&router, "/api/v1/not-a-collection").await;
    assert_eq!(unknown.status, StatusCode::NOT_FOUND);

    // 集合自省
    let collections = common::get(&router, "/api/v1/collections").await.json();
    let names: Vec<String> = collections["collections"]
        .as_array()
        .unwrap()
        .iter()
        .map(|item| item["collection"].as_str().unwrap().to_string())
        .collect();
    for expected in [
        "favorites",
        "histories",
        "folders",
        "links",
        "follows",
        "read-preferences",
        "read-chapters",
        "search-bookmarks",
        "search-subscriptions",
        "settings",
    ] {
        assert!(names.contains(&expected.to_string()), "{names:?}");
    }
}

#[tokio::test]
async fn settings_and_follows_roundtrip() {
    let state = common::state();
    let router = app(state);

    let setting = common::put(
        &router,
        "/api/v1/settings/1",
        json!({ "id": 1, "globalSettingData": "{\"a\":1}", "jmJwt": "jwt" }),
    )
    .await;
    assert_eq!(setting.status, StatusCode::CREATED, "{}", setting.text());
    let settings = common::get(&router, "/api/v1/settings").await.json();
    assert_eq!(settings["items"][0]["jmJwt"], json!("jwt"));

    let follow = common::put(
        &router,
        "/api/v1/follows/bika:c4",
        json!({
            "source": "bika",
            "comicId": "c4",
            "title": "Follow",
            "lastChapterCount": 2,
            "detectedChapterCount": 3,
            "hasUpdate": 1,
            "updatedAt": 1
        }),
    )
    .await;
    assert_eq!(follow.status, StatusCode::CREATED, "{}", follow.text());
    assert_eq!(follow.json()["item"]["hasUpdate"], json!(1));

    // 搜索书签与阅读偏好也能写
    let bookmark = common::put(
        &router,
        "/api/v1/search-bookmarks/sb1",
        json!({ "source": "bika", "keyword": "kw", "anchorPage": 2, "updatedAt": 1 }),
    )
    .await;
    assert_eq!(bookmark.status, StatusCode::CREATED, "{}", bookmark.text());

    // 搜索订阅：软删除（写 deleted 标记），列白名单含巡检字段。
    let subscription = common::put(
        &router,
        "/api/v1/search-subscriptions/sub:bika:abc",
        json!({
            "source": "bika",
            "keyword": "kw",
            "externJson": "{\"sort\":\"new\"}",
            "lastFirstComicId": "c1",
            "lastFirstChapterCount": 3,
            "detectedFirstChapterCount": 5,
            "hasUpdate": 1,
            "updateTime": 10,
            "updatedAt": 10
        }),
    )
    .await;
    assert_eq!(
        subscription.status,
        StatusCode::CREATED,
        "{}",
        subscription.text()
    );
    assert_eq!(subscription.json()["item"]["hasUpdate"], json!(1));

    let preference = common::put(
        &router,
        "/api/v1/read-preferences/bika:c4",
        json!({ "source": "bika", "comicId": "c4", "readMode": 1, "updatedAt": 1 }),
    )
    .await;
    assert_eq!(
        preference.status,
        StatusCode::CREATED,
        "{}",
        preference.text()
    );
}
