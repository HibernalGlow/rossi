//! 集成测试的共享工具：应用内 HTTP 调用、mock 图源、测试插件脚本、mock 云服务。

#![allow(dead_code)]

pub mod mock_cloud;

use std::net::SocketAddr;
use std::sync::atomic::{AtomicU64, Ordering};

use axum::Router;
use axum::body::Body;
use axum::http::{HeaderMap, Method, Request, StatusCode, header};
use axum::response::Response;
use axum::routing::get as axum_get;
use breeze_server::state::AppState;
use breeze_server::{Config, app};
use http_body_util::BodyExt;
use serde_json::Value;
use tower::ServiceExt;

static SEQ: AtomicU64 = AtomicU64::new(0);

/// 一次 HTTP 调用的结果。
pub struct ApiResponse {
    pub status: StatusCode,
    pub headers: HeaderMap,
    pub body: Vec<u8>,
}

impl ApiResponse {
    pub fn json(&self) -> Value {
        serde_json::from_slice(&self.body).unwrap_or_else(|error| {
            panic!(
                "response body is not JSON ({error}): {}",
                String::from_utf8_lossy(&self.body)
            )
        })
    }

    pub fn text(&self) -> String {
        String::from_utf8_lossy(&self.body).to_string()
    }
}

/// 构造一个临时数据目录的状态（每个测试独立）。
pub fn state() -> AppState {
    let sequence = SEQ.fetch_add(1, Ordering::SeqCst);
    let dir = std::env::temp_dir().join(format!(
        "breeze_server_it_{}_{}",
        std::process::id(),
        sequence
    ));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    AppState::new(Config::new("127.0.0.1", 0, dir)).expect("build state")
}

/// 在应用内发一次请求（不经过网络）。
pub async fn call(router: &Router, method: Method, uri: &str, body: Option<Value>) -> ApiResponse {
    let text = body.map(|value| value.to_string());
    call_raw(router, method, uri, &[], text.as_deref()).await
}

/// 在应用内发一次请求，可附加任意请求头与原始 body。
///
/// 浏览器跨域测试需要自己写 `Origin` / `Access-Control-Request-*` 头，
/// 错误路径测试需要发送不是合法 JSON 的 body，所以这里不做任何加工。
pub async fn call_raw(
    router: &Router,
    method: Method,
    uri: &str,
    headers: &[(&str, &str)],
    body: Option<&str>,
) -> ApiResponse {
    let mut builder = Request::builder().method(method).uri(uri);
    for (name, value) in headers {
        builder = builder.header(*name, *value);
    }
    let request_body = match body {
        Some(text) => {
            builder = builder.header(header::CONTENT_TYPE, "application/json");
            Body::from(text.to_string())
        }
        None => Body::empty(),
    };
    let request = builder.body(request_body).expect("build request");
    let response: Response = router.clone().oneshot(request).await.expect("send request");
    let status = response.status();
    let headers = response.headers().clone();
    let body = response
        .into_body()
        .collect()
        .await
        .expect("read body")
        .to_bytes()
        .to_vec();
    ApiResponse {
        status,
        headers,
        body,
    }
}

pub async fn get(router: &Router, uri: &str) -> ApiResponse {
    call(router, Method::GET, uri, None).await
}

pub async fn post(router: &Router, uri: &str, body: Value) -> ApiResponse {
    call(router, Method::POST, uri, Some(body)).await
}

pub async fn put(router: &Router, uri: &str, body: Value) -> ApiResponse {
    call(router, Method::PUT, uri, Some(body)).await
}

pub async fn patch(router: &Router, uri: &str, body: Value) -> ApiResponse {
    call(router, Method::PATCH, uri, Some(body)).await
}

pub async fn delete(router: &Router, uri: &str) -> ApiResponse {
    call(router, Method::DELETE, uri, None).await
}

/// 一个 1x1 的透明 PNG（固定字节，便于断言导出内容）。
pub const TEST_PNG: &[u8] = &[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
    0x42, 0x60, 0x82,
];

/// 起一个本地 mock 图源（`GET /img/{index}.png`），返回 (base_url, 关停句柄)。
pub async fn spawn_image_server() -> (String, tokio::task::JoinHandle<()>) {
    let router = Router::new().route(
        "/img/{name}",
        axum_get(
            |axum::extract::Path(name): axum::extract::Path<String>| async move {
                let mut bytes = TEST_PNG.to_vec();
                if name == "partial.png" {
                    return axum::http::Response::builder()
                        .status(axum::http::StatusCode::PARTIAL_CONTENT)
                        .header(header::CONTENT_TYPE, "image/png")
                        .header("x-image-origin", "mock-upstream")
                        .body(axum::body::Body::from(bytes))
                        .expect("build partial image response");
                }
                if name == "not-found.png" || name == "service-unavailable.png" {
                    let status = if name == "not-found.png" {
                        axum::http::StatusCode::NOT_FOUND
                    } else {
                        axum::http::StatusCode::SERVICE_UNAVAILABLE
                    };
                    return axum::http::Response::builder()
                        .status(status)
                        .header(header::CONTENT_TYPE, "image/png")
                        .header("x-image-origin", "mock-error-upstream")
                        .body(axum::body::Body::from(bytes))
                        .expect("build error image response");
                }
                // 让不同图片内容不同，便于断言「每页都写了一一对应的字节」。
                bytes.extend_from_slice(name.as_bytes());
                axum::http::Response::builder()
                    .header(header::CONTENT_TYPE, "image/png")
                    .body(axum::body::Body::from(bytes))
                    .expect("build image response")
            },
        ),
    );
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr: SocketAddr = listener.local_addr().unwrap();
    let handle = tokio::spawn(async move {
        let _ = axum::serve(listener, router).await;
    });
    (format!("http://{addr}"), handle)
}

/// 测试插件：详情两章、每章两页，图片走 mock 图源。
pub fn test_plugin_script(uuid: &str, image_base: &str) -> String {
    format!(
        r#"
async function init() {{ return {{ ok: true }}; }}

async function getInfo() {{
  return {{ name: 'Test Plugin', uuid: '{uuid}', version: '1.2.3' }};
}}

async function getComicDetail(args) {{
  return {{
    scheme: {{ version: '1.0.0' }},
    data: {{
      normal: {{
        comicInfo: {{
          id: args.comicId,
          title: 'Test Comic',
          description: 'integration test comic',
          cover: {{ path: 'cover.png', fileServer: '{image_base}' }},
          creator: {{ name: 'tester' }},
          titleMeta: [],
          metadata: []
        }},
        eps: [
          {{ id: 'ch1', name: 'Chapter One', order: 1 }},
          {{ id: 'ch2', name: 'Chapter Two', order: 2 }}
        ],
        totalViews: 7,
        totalLikes: 3,
        totalComments: 1,
        isFavourite: true,
        isLiked: false,
        allowComments: true,
        allowLike: true,
        allowCollected: true,
        allowDownload: true
      }}
    }}
  }};
}}

async function getChapter(args) {{
  return {{
    data: {{
      chapter: {{
        id: args.chapterId,
        name: 'Chapter ' + args.chapterId,
        pages: [
          {{ url: '{image_base}/img/' + args.chapterId + '-1.png', path: '1.png' }},
          {{ url: '{image_base}/img/' + args.chapterId + '-2.png', path: '2.png' }}
        ]
      }}
    }}
  }};
}}

async function fetchImageBytes(args) {{
  const response = await fetch(args.url);
  const buffer = await response.arrayBuffer();
  if (!response.ok) {{
    const error = new Error(`Request failed with status ${{response.status}}`);
    error.response = {{ status: response.status, data: buffer, headers: response.headers }};
    throw error;
  }}
  return new Uint8Array(buffer);
}}

module.exports = {{ init, getInfo, getComicDetail, getChapter, fetchImageBytes }};
"#
    )
}

/// 安装测试插件并返回路由 + 状态。
pub async fn install_test_plugin(state: &AppState, uuid: &str, image_base: &str) {
    let script = test_plugin_script(uuid, image_base);
    let response = post(
        &app(state.clone()),
        "/api/v1/plugins/install",
        serde_json::json!({
            "uuid": uuid,
            "name": "Test Plugin",
            "version": "1.2.3",
            "script": script,
        }),
    )
    .await;
    assert_eq!(
        response.status,
        StatusCode::OK,
        "install: {}",
        response.text()
    );
}

/// 轮询任务直到结束（最多等待 30 秒）。
pub async fn wait_for_task(router: &Router, key: &str) -> Value {
    for _ in 0..600 {
        let response = get(router, "/api/v1/downloads/tasks").await;
        assert_eq!(response.status, StatusCode::OK);
        let body = response.json();
        let tasks = body["items"].as_array().cloned().unwrap_or_default();
        if let Some(task) = tasks
            .iter()
            .find(|task| task["key"] == Value::String(key.to_string()))
        {
            let status = task["status"].as_str().unwrap_or_default();
            if status != "queued" && status != "running" {
                return task.clone();
            }
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    panic!("download task {key} did not finish in time");
}
