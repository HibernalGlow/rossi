//! 云同步负载的压缩与加密。
//!
//! 与 Dart 侧 `ComicSyncCore.encodeEncryptedPayload` / `decodeEncryptedPayload`
//! 完全一致，云端数据因此可以在「独立 App」与「breeze-server」之间互换：
//!
//! - 压缩：brotli（quality 11 / lgwin 24 / buffer 4096），对应 Dart 的
//!   `compressExtreme`；
//! - 加密：AES-256-CTR，`key = sha256(passphrase)`，
//!   `iv = sha256("{passphrase}\u{0000}iv")[..16]`；
//! - 空密钥使用内置默认 key / iv，兼容旧数据。

use aes::Aes256;
use aes::cipher::{KeyIvInit, StreamCipher};
use anyhow::{Context, Result};
use ctr::Ctr128BE;
use sha2::{Digest, Sha256};
use std::io::{Read, Write};

/// 内置默认密钥（`ComicSyncCore._defaultEncryptionKey`，32 字节）。
const DEFAULT_ENCRYPTION_KEY: &[u8; 32] = b"XY!Ex3j3hP^BGPFanYEjBA!L!oD2kkCN";
/// 内置默认 IV（`ComicSyncCore._defaultEncryptionIv`，16 字节）。
const DEFAULT_ENCRYPTION_IV: &[u8; 16] = b"7qFwTxwH&iyuw35f";

/// brotli 压缩缓冲区大小，与 `compressExtreme` 一致。
const BROTLI_BUFFER_SIZE: usize = 4096;
/// brotli 质量，与 `compressExtreme` 一致。
const BROTLI_QUALITY: u32 = 11;
/// brotli 窗口大小，与 `compressExtreme` 一致。
const BROTLI_LGWIN: u32 = 24;

/// `md5` 十六进制小写（与 Dart `md5.convert(data).toString()` 一致）。
pub fn md5_hex(data: &[u8]) -> String {
    let digest = md5::compute(data).0;
    let mut out = String::with_capacity(32);
    for byte in digest {
        out.push_str(&format!("{byte:02x}"));
    }
    out
}

/// 按 passphrase 派生 `(key, iv)`。
fn key_material(passphrase: &str) -> ([u8; 32], [u8; 16]) {
    if passphrase.is_empty() {
        return (*DEFAULT_ENCRYPTION_KEY, *DEFAULT_ENCRYPTION_IV);
    }
    let key: [u8; 32] = Sha256::digest(passphrase.as_bytes()).into();
    let iv_hash = Sha256::digest(format!("{passphrase}\u{0000}iv").as_bytes());
    let mut iv = [0u8; 16];
    iv.copy_from_slice(&iv_hash[..16]);
    (key, iv)
}

/// AES-256-CTR 加密（无填充，与 Dart `Encrypter(AES(key, mode: AESMode.ctr))` 一致）。
fn encrypt_bytes(bytes: &[u8], passphrase: &str) -> Vec<u8> {
    let (key, iv) = key_material(passphrase);
    let mut cipher = Ctr128BE::<Aes256>::new(&key.into(), &iv.into());
    let mut out = bytes.to_vec();
    cipher.apply_keystream(&mut out);
    out
}

/// AES-256-CTR 解密（CTR 对称，直接复用加密路径）。
fn decrypt_bytes(bytes: &[u8], passphrase: &str) -> Vec<u8> {
    encrypt_bytes(bytes, passphrase)
}

fn compress(data: &[u8]) -> Result<Vec<u8>> {
    let mut compressed = Vec::new();
    {
        let mut writer = brotli::CompressorWriter::new(
            &mut compressed,
            BROTLI_BUFFER_SIZE,
            BROTLI_QUALITY,
            BROTLI_LGWIN,
        );
        writer.write_all(data).context(rquickjs_playground::tr!(
            "failed-to-write-compressed-stream-data"
        ))?;
        writer.flush().context(rquickjs_playground::tr!(
            "failed-to-flush-compressed-stream"
        ))?;
    }
    Ok(compressed)
}

fn decompress(data: &[u8]) -> Result<Vec<u8>> {
    let mut reader = brotli::reader::Decompressor::new(data, BROTLI_BUFFER_SIZE);
    let mut out = Vec::new();
    reader
        .read_to_end(&mut out)
        .context(rquickjs_playground::tr!(
            "brotli-decompression-failed-data-may-be-corrupted"
        ))?;
    Ok(out)
}

/// 压缩 + 加密，返回云端存储的字节。
pub fn encode_payload(raw: &[u8], passphrase: &str) -> Result<Vec<u8>> {
    Ok(encrypt_bytes(&compress(raw)?, passphrase))
}

/// 解密 + 解压。
///
/// 与 Dart 行为一致：自定义密钥失败时会回退一次默认密钥，兼容旧数据；
/// 两次都失败则视为「无法用当前密钥解密」。
pub fn decode_payload(bytes: &[u8], passphrase: &str) -> Result<Vec<u8>> {
    let decoded = if passphrase.is_empty() {
        try_decode(bytes, "")
    } else {
        try_decode(bytes, passphrase).or_else(|| try_decode(bytes, ""))
    };
    decoded.ok_or_else(decryption_error)
}

/// 用一次密钥尝试解密 + 解压。
///
/// 空结果按失败处理：合法负载永远是 JSON 对象，而 AES-CTR 用错误密钥解出的
/// 随机字节有概率被 brotli 当成空流（`read_to_end` 不会因为校验失败而报错），
/// 若把它当成功，错误密钥就会漏到 JSON 解析阶段，最终报 500 而不是「解密失败」。
fn try_decode(bytes: &[u8], passphrase: &str) -> Option<Vec<u8>> {
    decompress(&decrypt_bytes(bytes, passphrase))
        .ok()
        .filter(|raw| !raw.is_empty())
}

/// 构造带上 [`SyncDecryptionError`] 类型的 `anyhow::Error`，
/// 调用方可以据此区分「密钥不对」与其它同步失败。
fn decryption_error() -> anyhow::Error {
    anyhow::Error::new(SyncDecryptionError)
}

/// 云端数据无法用当前密钥解密（UI 应提示密钥错误，并允许强制覆盖上传）。
#[derive(Debug, Clone, Copy)]
pub struct SyncDecryptionError;

impl SyncDecryptionError {
    /// 与 Dart `SyncDecryptionException` 相同的默认文案。
    pub const MESSAGE: &'static str = "同步数据解密失败，请检查自定义同步密钥";
}

impl std::fmt::Display for SyncDecryptionError {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        formatter.write_str(Self::MESSAGE)
    }
}

impl std::error::Error for SyncDecryptionError {}

/// 判断一个 `anyhow::Error` 是否源于解密失败。
pub fn is_decryption_error(error: &anyhow::Error) -> bool {
    error.chain().any(|cause| cause.is::<SyncDecryptionError>())
}

/// 判断一个 `anyhow::Error` 是否源于远端资源不存在（404 / NoSuchKey）。
pub fn is_not_found_error(error: &anyhow::Error) -> bool {
    let message = format!("{error:#}");
    let lower = message.to_lowercase();
    message.contains("404")
        || message.contains("NoSuchKey")
        || message.contains("NoSuchObject")
        || message.contains("NotFound")
        || lower.contains("does not exist")
        || lower.contains("specified key")
        || lower.contains("no such key")
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 用 Dart 侧同一套派生规则独立算一遍，确保 Rust 实现没有跑偏。
    #[test]
    fn key_material_matches_the_dart_formula() {
        let (key, iv) = key_material("breeze-test-key");
        let expected_key: [u8; 32] = Sha256::digest(b"breeze-test-key").into();
        let expected_iv_hash = Sha256::digest(format!("breeze-test-key{}iv", '\u{0}').as_bytes());
        assert_eq!(key, expected_key);
        assert_eq!(&iv[..], &expected_iv_hash[..16]);

        let (default_key, default_iv) = key_material("");
        assert_eq!(&default_key, DEFAULT_ENCRYPTION_KEY);
        assert_eq!(&default_iv, DEFAULT_ENCRYPTION_IV);
    }

    #[test]
    fn payload_roundtrips_with_custom_and_default_keys() {
        let raw = br#"{"version":"v1","favorites":[]}"#.to_vec();
        for passphrase in ["", "breeze-test-key"] {
            let encoded = encode_payload(&raw, passphrase).unwrap();
            assert_ne!(encoded, raw, "payload must be encrypted");
            assert_eq!(decode_payload(&encoded, passphrase).unwrap(), raw);
        }
    }

    #[test]
    fn decoding_with_a_wrong_key_reports_a_decryption_error() {
        let raw = br#"{"version":"v1"}"#.to_vec();
        let encoded = encode_payload(&raw, "first-key").unwrap();
        let error = decode_payload(&encoded, "second-key").unwrap_err();
        assert!(is_decryption_error(&error), "{error:#}");
        assert_eq!(error.to_string(), SyncDecryptionError::MESSAGE);
    }

    #[test]
    fn empty_decode_results_are_treated_as_a_decryption_failure() {
        // 合法负载永远是 JSON 对象：解出空内容只可能是错误密钥的伪成功，
        // 必须报「解密失败」，不能漏到 JSON 解析阶段变成 500。
        let encoded = encode_payload(b"", "breeze-test-key").unwrap();
        let error = decode_payload(&encoded, "breeze-test-key").unwrap_err();
        assert!(is_decryption_error(&error), "{error:#}");
    }

    #[test]
    fn md5_matches_the_dart_hex_representation() {
        assert_eq!(md5_hex(b""), "d41d8cd98f00b204e9800998ecf8427e");
        assert_eq!(md5_hex(b"abc"), "900150983cd24fb0d6963f7d28e17f72");
    }

    #[test]
    fn not_found_detection_covers_the_known_markers() {
        use anyhow::anyhow;
        assert!(is_not_found_error(&anyhow!("HTTP 404 Not Found")));
        assert!(is_not_found_error(&anyhow!("NoSuchKey")));
        assert!(!is_not_found_error(&anyhow!("HTTP 500")));
    }
}
