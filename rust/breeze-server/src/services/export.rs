//! 流式 ZIP / CBZ 导出。
//!
//! 直接从磁盘上的原始文件读、以 Store（不压缩）方式写进 ZIP 字节流，
//! **不落临时压缩包**：一边打包一边通过有界 channel 推给 HTTP 响应。
//! 图片格式自身已经压缩过，Store 是正确选择，也让导出速度接近磁盘带宽。

use std::io::{self, Write};
use std::path::PathBuf;

use axum::body::Bytes;
use tokio::sync::mpsc;
use tokio_stream::wrappers::ReceiverStream;

/// 每次 flush 到响应体的目标大小。
const CHUNK_SIZE: usize = 256 * 1024;
/// 有界 channel 容量：慢客户端最多拖住这条管道，不会把整包读进内存。
const CHANNEL_CAPACITY: usize = 8;

/// 导出条目的数据来源。
#[derive(Clone, Debug)]
pub enum ExportSource {
    /// 磁盘上的文件（逐块读，不整读进内存）。
    File(PathBuf),
    /// 内存里的小文件（comic_info.json 之类）。
    Bytes(Vec<u8>),
}

/// ZIP 里的一个条目。
#[derive(Clone, Debug)]
pub struct ExportEntry {
    /// ZIP 内路径（用 `/` 分隔）。
    pub name: String,
    pub source: ExportSource,
}

/// 生成一个流式 ZIP 响应体。
pub fn stream_zip(entries: Vec<ExportEntry>) -> ReceiverStream<Result<Bytes, io::Error>> {
    let (tx, rx) = mpsc::channel(CHANNEL_CAPACITY);
    tokio::task::spawn_blocking(move || {
        if let Err(error) = write_archive(entries, tx.clone()) {
            // 客户端断开时 send 会失败，无需再报。
            let _ = tx.blocking_send(Err(error));
        }
    });
    ReceiverStream::new(rx)
}

fn write_archive(
    entries: Vec<ExportEntry>,
    tx: mpsc::Sender<Result<Bytes, io::Error>>,
) -> io::Result<()> {
    let writer = ChannelWriter::new(tx);
    // `new_stream` 只需要 Write：ZIP 尾部用 data descriptor，不需要回填偏移。
    let mut zip = zip::ZipWriter::new_stream(writer);
    let options = zip::write::SimpleFileOptions::default()
        .compression_method(zip::CompressionMethod::Stored)
        .large_file(true);

    for entry in entries {
        zip.start_file(entry.name.as_str(), options)
            .map_err(to_io_error)?;
        match entry.source {
            ExportSource::Bytes(bytes) => zip.write_all(&bytes)?,
            ExportSource::File(path) => {
                let mut file = std::fs::File::open(&path)?;
                io::copy(&mut file, &mut zip)?;
            }
        }
    }

    // `new_stream` 的 finish 返回 StreamWriter，取出内部的 channel writer 再收尾。
    let writer = zip.finish().map_err(to_io_error)?.into_inner();
    writer.finish()
}

fn to_io_error(error: zip::result::ZipError) -> io::Error {
    match error {
        zip::result::ZipError::Io(error) => error,
        other => io::Error::new(io::ErrorKind::InvalidData, other.to_string()),
    }
}

/// 把 `ZipWriter` 的写入切成块，逐个推进 channel。
struct ChannelWriter {
    tx: mpsc::Sender<Result<Bytes, io::Error>>,
    buffer: Vec<u8>,
}

impl ChannelWriter {
    fn new(tx: mpsc::Sender<Result<Bytes, io::Error>>) -> Self {
        Self {
            tx,
            buffer: Vec::with_capacity(CHUNK_SIZE),
        }
    }

    /// 推完剩余字节后关掉发送端，让响应流正常结束。
    fn finish(mut self) -> io::Result<()> {
        self.flush_chunk()
    }

    fn flush_chunk(&mut self) -> io::Result<()> {
        if self.buffer.is_empty() {
            return Ok(());
        }
        let chunk = std::mem::take(&mut self.buffer);
        self.tx
            .blocking_send(Ok(Bytes::from(chunk)))
            .map_err(|_| io::Error::new(io::ErrorKind::BrokenPipe, "client disconnected"))
    }
}

impl Write for ChannelWriter {
    fn write(&mut self, data: &[u8]) -> io::Result<usize> {
        // 大块直接推，小块先攒着，避免每个 ZIP 头都单独走一次 channel。
        if data.len() >= CHUNK_SIZE {
            self.flush_chunk()?;
            self.tx
                .blocking_send(Ok(Bytes::copy_from_slice(data)))
                .map_err(|_| io::Error::new(io::ErrorKind::BrokenPipe, "client disconnected"))?;
            return Ok(data.len());
        }
        self.buffer.extend_from_slice(data);
        if self.buffer.len() >= CHUNK_SIZE {
            self.flush_chunk()?;
        }
        Ok(data.len())
    }

    fn flush(&mut self) -> io::Result<()> {
        self.flush_chunk()
    }
}

/// 导出条目的扩展名。
///
/// 磁盘上的文件名是 hash（没有扩展名），所以优先用资产 key 里的扩展名；
/// key 里也没有时按文件头魔数判断，最后兜底 `webp`。
pub fn entry_extension(asset_key: &str, path: &std::path::Path) -> String {
    if let Some(extension) = std::path::Path::new(asset_key)
        .extension()
        .and_then(|value| value.to_str())
    {
        let lower = extension.to_ascii_lowercase();
        if matches!(
            lower.as_str(),
            "jpg" | "jpeg" | "png" | "webp" | "gif" | "avif" | "heic" | "bmp"
        ) {
            return lower;
        }
    }
    sniff_extension(path).to_string()
}

fn sniff_extension(path: &std::path::Path) -> &'static str {
    use std::io::Read;
    let Ok(mut file) = std::fs::File::open(path) else {
        return "webp";
    };
    let mut head = [0u8; 16];
    let read = file.read(&mut head).unwrap_or(0);
    match super::image::detect_content_type(&head[..read]) {
        "image/jpeg" => "jpg",
        "image/png" => "png",
        "image/gif" => "gif",
        "image/avif" => "avif",
        "image/heic" => "heic",
        "image/bmp" => "bmp",
        _ => "webp",
    }
}

/// 生成安全的 ZIP 内文件名（去掉路径分隔符等危险字符）。
pub fn safe_entry_name(raw: &str, fallback: &str) -> String {
    let cleaned: String = raw
        .trim()
        .chars()
        .map(|ch| match ch {
            '<' | '>' | ':' | '"' | '|' | '?' | '*' | '\\' | '/' => '_',
            ch if ch.is_control() => '_',
            ch => ch,
        })
        .collect();
    let cleaned = cleaned.trim_matches(['.', ' ']).to_string();
    if cleaned.is_empty() {
        fallback.to_string()
    } else {
        cleaned
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn derives_extensions_from_key_then_magic() {
        let dir = std::env::temp_dir().join("breeze_server_export_ext");
        std::fs::create_dir_all(&dir).unwrap();
        let png = dir.join("hash-without-extension");
        std::fs::write(&png, [0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]).unwrap();
        assert_eq!(entry_extension("00001.png", &png), "png");
        assert_eq!(entry_extension("00001.JPEG", &png), "jpeg");
        assert_eq!(entry_extension("https://x/a.webp", &png), "webp");
        // key 无扩展名时按魔数
        assert_eq!(entry_extension("00001", &png), "png");
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn sanitizes_entry_names() {
        assert_eq!(safe_entry_name("a/b:c*?", "x"), "a_b_c__");
        assert_eq!(safe_entry_name("   ", "fallback"), "fallback");
        assert_eq!(safe_entry_name("..", "fallback"), "fallback");
        assert_eq!(safe_entry_name("Chapter 1", "x"), "Chapter 1");
    }
}
