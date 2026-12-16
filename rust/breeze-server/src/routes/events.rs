//! 实时事件订阅（WebSocket）：下载进度、任务状态与 SQLite 表变更。

use std::collections::HashSet;

use axum::extract::State;
use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::response::Response;
use serde::Deserialize;
use serde_json::json;
use tokio::sync::broadcast;

use crate::db::plugins::now_millis;
use crate::events::ServerEvent;
use crate::state::AppState;

/// `GET /api/v1/ws`
///
/// 服务端向客户端推送 JSON 文本帧，格式为：
/// `{"kind": "...", "at": <epochMs>, "data": ...}`
///
/// 事件类型：
/// - `hello`：连接建立（带服务端版本与 schemaVersion）；
/// - `download.task`：任务入队 / 开始 / 结束 / 取消；
/// - `download.progress`：下载进度（章节数、页数）；
/// - `db.change`：SQLite 表变更（哪些表被写过）；
/// - `lagged`：客户端消费过慢导致部分广播事件被跳过；
/// - `pong`：响应客户端的 `{"type": "ping"}`。
///
/// 客户端可选发送控制消息：
/// - `{"type": "ping"}` → 回复 `pong`；
/// - `{"type": "subscribe", "kinds": ["download.progress", ...]}` → 按事件类型过滤
///   （传空数组或包含 `"*"` 恢复订阅全部事件）。
pub async fn ws(ws: WebSocketUpgrade, State(state): State<AppState>) -> Response {
    ws.on_upgrade(move |socket| handle_socket(socket, state))
}

#[derive(Debug, Deserialize)]
#[serde(tag = "type", rename_all = "camelCase")]
enum ClientMessage {
    Ping,
    Subscribe {
        #[serde(default)]
        kinds: Vec<String>,
    },
}

async fn handle_socket(mut socket: WebSocket, state: AppState) {
    let mut receiver = state.events.subscribe();
    let hello = ServerEvent {
        kind: "hello".to_string(),
        at: now_millis(),
        data: json!({
            "version": env!("CARGO_PKG_VERSION"),
            "schemaVersion": state.db.schema_version().unwrap_or(0),
        }),
    };
    if send_event(&mut socket, &hello).await.is_err() {
        return;
    }

    let mut filter: Option<HashSet<String>> = None;

    loop {
        tokio::select! {
            incoming = socket.recv() => {
                match incoming {
                    Some(Ok(Message::Text(text))) => {
                        if !handle_client_text(&mut socket, &text, &mut filter).await {
                            break;
                        }
                    }
                    Some(Ok(Message::Close(_))) | Some(Err(_)) | None => break,
                    Some(Ok(_)) => {}
                }
            }
            broadcast_msg = receiver.recv() => {
                match broadcast_msg {
                    Ok(event) => {
                        if let Some(allowed) = &filter {
                            if !allowed.contains(&event.kind) {
                                continue;
                            }
                        }
                        if send_event(&mut socket, &event).await.is_err() {
                            break;
                        }
                    }
                    Err(broadcast::error::RecvError::Lagged(skipped)) => {
                        let lagged = ServerEvent {
                            kind: "lagged".to_string(),
                            at: now_millis(),
                            data: json!({ "skipped": skipped }),
                        };
                        if send_event(&mut socket, &lagged).await.is_err() {
                            break;
                        }
                    }
                    Err(broadcast::error::RecvError::Closed) => break,
                }
            }
        }
    }
}

async fn handle_client_text(
    socket: &mut WebSocket,
    text: &str,
    filter: &mut Option<HashSet<String>>,
) -> bool {
    let Ok(command) = serde_json::from_str::<ClientMessage>(text) else {
        return true;
    };
    match command {
        ClientMessage::Ping => {
            let pong = ServerEvent {
                kind: "pong".to_string(),
                at: now_millis(),
                data: json!({}),
            };
            send_event(socket, &pong).await.is_ok()
        }
        ClientMessage::Subscribe { kinds } => {
            if kinds.is_empty() || kinds.iter().any(|k| k == "*") {
                *filter = None;
            } else {
                *filter = Some(kinds.into_iter().collect());
            }
            true
        }
    }
}

async fn send_event(socket: &mut WebSocket, event: &ServerEvent) -> Result<(), ()> {
    let payload = serde_json::to_string(event).map_err(|_| ())?;
    socket
        .send(Message::Text(payload.into()))
        .await
        .map_err(|_| ())
}
