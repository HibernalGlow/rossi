//! 进程内事件总线：下载进度 / 任务状态 / SQLite 表变更 → WebSocket。

use breeze_core::db::sql;
use serde::Serialize;
use serde_json::Value;
use tokio::sync::broadcast;

use crate::db::Db;
use crate::db::plugins::now_millis;

/// 广播容量：慢客户端只保留最近的这么多条事件，超出后丢弃旧事件而不是阻塞写端。
const CHANNEL_CAPACITY: usize = 256;

/// 一条服务端事件。
#[derive(Clone, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ServerEvent {
    /// 事件类型：`download.task` / `download.progress` / `db.change`。
    pub kind: String,
    pub at: i64,
    pub data: Value,
}

/// 多生产者多消费者的广播总线。
#[derive(Debug)]
pub struct EventBus {
    tx: broadcast::Sender<ServerEvent>,
}

impl Default for EventBus {
    fn default() -> Self {
        Self::new()
    }
}

impl EventBus {
    pub fn new() -> Self {
        let (tx, _) = broadcast::channel(CHANNEL_CAPACITY);
        Self { tx }
    }

    pub fn subscribe(&self) -> broadcast::Receiver<ServerEvent> {
        self.tx.subscribe()
    }

    pub fn publish(&self, kind: &str, data: Value) {
        let event = ServerEvent {
            kind: kind.to_string(),
            at: now_millis(),
            data,
        };
        // 没有订阅者时 send 返回 Err，这不是错误：WebSocket 订阅是可选观察者。
        let _ = self.tx.send(event);
    }

    /// 把 SQLite 的表变更广播接进事件总线。
    ///
    /// `ChangeBus` 的回调在 SQL 线程上同步执行，这里只做一次 clone + send，
    /// 不阻塞写事务。
    pub fn attach_db_changes(&self, db: &Db) -> anyhow::Result<()> {
        let handle = sql::get(db.handle())?;
        let bus = self.clone();
        handle
            .bus
            .add_listener(Box::new(move |tables: Vec<String>| {
                bus.publish("db.change", serde_json::json!({ "tables": tables }));
            }));
        Ok(())
    }
}

impl Clone for EventBus {
    fn clone(&self) -> Self {
        Self {
            tx: self.tx.clone(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn publish_reaches_subscribers() {
        let bus = EventBus::new();
        let mut rx = bus.subscribe();
        bus.publish("download.progress", serde_json::json!({"done": 1}));
        let event = rx.recv().await.unwrap();
        assert_eq!(event.kind, "download.progress");
        assert_eq!(event.data["done"], serde_json::json!(1));
    }

    #[test]
    fn publish_without_subscribers_is_not_an_error() {
        EventBus::new().publish("x", Value::Null);
    }

    #[tokio::test]
    async fn db_changes_are_bridged_to_the_bus() {
        let (db, path) = crate::test_support::temp_db("events_bridge");
        let bus = EventBus::new();
        bus.attach_db_changes(&db).unwrap();
        let mut rx = bus.subscribe();

        db.execute(
            "INSERT INTO \"PluginInfo\" (\"uuid\", \"getInfoJson\") VALUES (?, ?)",
            &[
                Value::String("bridge-test".to_string()),
                Value::String("{}".to_string()),
            ],
        )
        .unwrap();

        let event = tokio::time::timeout(std::time::Duration::from_secs(5), rx.recv())
            .await
            .expect("db change event")
            .unwrap();
        assert_eq!(event.kind, "db.change");
        let tables = event.data["tables"].as_array().cloned().unwrap_or_default();
        assert!(
            tables.iter().any(|table| table == "PluginInfo"),
            "{tables:?}"
        );

        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }
}
