//! HTTP 错误类型：统一的 JSON 错误响应。
//!
//! 单用户、无鉴权的服务不区分「未登录」之类的语义，因此只需要区分
//! 客户端错误（400/404/409）与服务端错误（500）。

use axum::Json;
use axum::http::StatusCode;
use axum::response::{IntoResponse, Response};
use serde_json::json;

/// API 错误。
#[derive(Debug)]
pub enum ApiError {
    /// 参数 / 请求体不合法。
    BadRequest(String),
    /// 资源不存在。
    NotFound(String),
    /// 状态冲突（例如任务已在运行）。
    Conflict(String),
    /// 带结构化 `reason` 的错误（云同步等需要客户端分支处理的场景）。
    Reasoned {
        status: StatusCode,
        reason: &'static str,
        message: String,
    },
    /// 其它内部错误。
    Internal(anyhow::Error),
}

pub type ApiResult<T> = Result<T, ApiError>;

impl ApiError {
    pub fn bad_request(message: impl Into<String>) -> Self {
        Self::BadRequest(message.into())
    }

    pub fn not_found(message: impl Into<String>) -> Self {
        Self::NotFound(message.into())
    }

    pub fn conflict(message: impl Into<String>) -> Self {
        Self::Conflict(message.into())
    }

    pub fn internal(error: impl Into<anyhow::Error>) -> Self {
        Self::Internal(error.into())
    }

    /// 409 + 结构化原因（例如 `sync_decryption_failed`）。
    pub fn conflict_with(reason: &'static str, message: impl Into<String>) -> Self {
        Self::Reasoned {
            status: StatusCode::CONFLICT,
            reason,
            message: message.into(),
        }
    }

    /// 400 + 结构化原因（例如 `sync_not_configured`）。
    pub fn bad_request_with(reason: &'static str, message: impl Into<String>) -> Self {
        Self::Reasoned {
            status: StatusCode::BAD_REQUEST,
            reason,
            message: message.into(),
        }
    }

    /// 错误响应里附带的 `error.reason`；没有结构化原因时为 `None`。
    pub fn reason(&self) -> Option<&'static str> {
        match self {
            Self::Reasoned { reason, .. } => Some(reason),
            _ => None,
        }
    }

    pub fn status(&self) -> StatusCode {
        match self {
            Self::BadRequest(_) => StatusCode::BAD_REQUEST,
            Self::NotFound(_) => StatusCode::NOT_FOUND,
            Self::Conflict(_) => StatusCode::CONFLICT,
            Self::Reasoned { status, .. } => *status,
            Self::Internal(_) => StatusCode::INTERNAL_SERVER_ERROR,
        }
    }

    pub fn message(&self) -> String {
        match self {
            Self::BadRequest(message) | Self::NotFound(message) | Self::Conflict(message) => {
                message.clone()
            }
            Self::Reasoned { message, .. } => message.clone(),
            Self::Internal(error) => format!("{error:#}"),
        }
    }
}

impl std::fmt::Display for ApiError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.message())
    }
}

impl std::error::Error for ApiError {}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let status = self.status();
        let message = self.message();
        if status == StatusCode::INTERNAL_SERVER_ERROR {
            tracing::error!("api error: {message}");
        }
        // `code` 保持数字（旧客户端按数字解析），新增的 `reason` 供需要分支
        // 处理的场景使用（云同步解密失败 / 已有同步在跑 等）。
        let body = match self.reason() {
            Some(reason) => json!({
                "error": {
                    "code": status.as_u16(),
                    "reason": reason,
                    "message": message,
                }
            }),
            None => json!({
                "error": {
                    "code": status.as_u16(),
                    "message": message,
                }
            }),
        };
        (status, Json(body)).into_response()
    }
}

impl From<anyhow::Error> for ApiError {
    fn from(error: anyhow::Error) -> Self {
        Self::Internal(error)
    }
}

impl From<std::io::Error> for ApiError {
    fn from(error: std::io::Error) -> Self {
        Self::Internal(anyhow::Error::new(error))
    }
}

impl From<serde_json::Error> for ApiError {
    fn from(error: serde_json::Error) -> Self {
        Self::BadRequest(format!("invalid JSON: {error}"))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reasoned_errors_expose_a_reason() {
        let error = ApiError::conflict_with("sync_decryption_failed", "boom");
        assert_eq!(error.status(), StatusCode::CONFLICT);
        assert_eq!(error.reason(), Some("sync_decryption_failed"));
        assert_eq!(ApiError::bad_request("x").reason(), None);
    }

    #[test]
    fn status_mapping_is_stable() {
        assert_eq!(ApiError::bad_request("x").status(), StatusCode::BAD_REQUEST);
        assert_eq!(ApiError::not_found("x").status(), StatusCode::NOT_FOUND);
        assert_eq!(ApiError::conflict("x").status(), StatusCode::CONFLICT);
        assert_eq!(
            ApiError::internal(anyhow::anyhow!("boom")).status(),
            StatusCode::INTERNAL_SERVER_ERROR
        );
        assert!(
            ApiError::internal(anyhow::anyhow!("boom"))
                .message()
                .contains("boom")
        );
    }
}
