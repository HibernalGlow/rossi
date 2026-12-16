//! WebSocket 实时订阅：首帧 hello、广播与表变更推送、订阅过滤与 ping/pong。

mod common;

use std::time::Duration;

use breeze_server::app;
use futures_util::{SinkExt, StreamExt};
use serde_json::{Value, json};
use tokio::net::TcpListener;
use tokio_tungstenite::connect_async;
use tokio_tungstenite::tungstenite::Message;

async fn recv_json(
    stream: &mut (impl StreamExt<Item = Result<Message, tokio_tungstenite::tungstenite::Error>> + Unpin),
) -> Value {
    loop {
        let msg = tokio::time::timeout(Duration::from_secs(5), stream.next())
            .await
            .expect("ws frame timeout")
            .expect("ws stream open")
            .expect("ws frame ok");
        if let Message::Text(text) = msg {
            return serde_json::from_str(&text).expect("valid json event");
        }
    }
}

#[tokio::test]
async fn ws_sends_hello_events_filter_and_pong() {
    let state = common::state();
    let router = app(state.clone());
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    let server = tokio::spawn(async move {
        let _ = axum::serve(listener, router).await;
    });

    let url = format!("ws://{addr}/api/v1/ws");
    let (mut ws, _) = connect_async(&url).await.expect("ws connect");

    // 1. 首帧 hello
    let hello = recv_json(&mut ws).await;
    assert_eq!(hello["kind"], json!("hello"));
    assert!(hello["data"]["schemaVersion"].as_i64().unwrap_or(0) >= 3);

    // 2. 广播事件立即送达
    state.events.publish(
        "download.progress",
        json!({ "key": "bika:1", "pagesDone": 3 }),
    );
    let progress = recv_json(&mut ws).await;
    assert_eq!(progress["kind"], json!("download.progress"));
    assert_eq!(progress["data"]["pagesDone"], json!(3));

    // 3. SQLite 表变更走同一条 WebSocket 连接
    state
        .db
        .execute(
            "INSERT INTO \"PluginInfo\" (\"uuid\", \"getInfoJson\") VALUES (?, ?)",
            &[json!("ws-test-uuid"), json!("{}")],
        )
        .unwrap();
    let change = recv_json(&mut ws).await;
    assert_eq!(change["kind"], json!("db.change"));
    assert!(
        change["data"]["tables"]
            .as_array()
            .unwrap()
            .iter()
            .any(|t| t == "PluginInfo")
    );

    // 4. 订阅过滤 + ping/pong
    ws.send(Message::Text(
        json!({ "type": "subscribe", "kinds": ["download.task"] })
            .to_string()
            .into(),
    ))
    .await
    .unwrap();
    // 稍作等待确保服务端先处理完 subscribe，再发事件
    tokio::time::sleep(Duration::from_millis(30)).await;

    state
        .events
        .publish("download.progress", json!({ "key": "filtered-out" }));
    state
        .events
        .publish("download.task", json!({ "key": "kept" }));
    ws.send(Message::Text(json!({ "type": "ping" }).to_string().into()))
        .await
        .unwrap();

    let task_event = recv_json(&mut ws).await;
    assert_eq!(task_event["kind"], json!("download.task"));
    assert_eq!(task_event["data"]["key"], json!("kept"));

    let pong = recv_json(&mut ws).await;
    assert_eq!(pong["kind"], json!("pong"));

    let _ = ws.close(None).await;
    server.abort();
}
