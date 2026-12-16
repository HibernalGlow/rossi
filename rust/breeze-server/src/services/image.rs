//! 图片类型嗅探。
//!
//! 下载目录里存的是插件返回的原始字节（WebP / JPEG / PNG / AVIF …），扩展名
//! 不一定可信，因此响应头一律按魔数判断。

/// 按魔数判断图片 Content-Type。
pub fn detect_content_type(bytes: &[u8]) -> &'static str {
    if bytes.starts_with(&[0xFF, 0xD8, 0xFF]) {
        return "image/jpeg";
    }
    if bytes.starts_with(b"\x89PNG\r\n\x1a\n") {
        return "image/png";
    }
    if bytes.len() >= 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        return "image/webp";
    }
    if bytes.starts_with(b"GIF87a") || bytes.starts_with(b"GIF89a") {
        return "image/gif";
    }
    if bytes.len() >= 12 && &bytes[4..8] == b"ftyp" {
        // ISO-BMFF：avif / heic 都是 ftyp 盒子，再往后看 brand。
        let brand = &bytes[8..12];
        if brand == b"avif" || brand == b"avis" {
            return "image/avif";
        }
        if brand == b"heic" || brand == b"heix" || brand == b"mif1" {
            return "image/heic";
        }
    }
    if bytes.starts_with(b"BM") {
        return "image/bmp";
    }
    "application/octet-stream"
}

/// 按扩展名给出 Content-Type（魔数判断失败时的兜底）。
pub fn detect_content_type_from_name(name: &str) -> &'static str {
    let lower = name.to_ascii_lowercase();
    match lower.rsplit_once('.').map(|(_, ext)| ext).unwrap_or("") {
        "jpg" | "jpeg" => "image/jpeg",
        "png" => "image/png",
        "webp" => "image/webp",
        "gif" => "image/gif",
        "avif" => "image/avif",
        "heic" => "image/heic",
        "bmp" => "image/bmp",
        _ => "application/octet-stream",
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detects_common_formats() {
        assert_eq!(detect_content_type(&[0xFF, 0xD8, 0xFF, 0x00]), "image/jpeg");
        assert_eq!(detect_content_type(b"\x89PNG\r\n\x1a\n0000"), "image/png");
        let mut webp = b"RIFF".to_vec();
        webp.extend_from_slice(&[0, 0, 0, 0]);
        webp.extend_from_slice(b"WEBP");
        assert_eq!(detect_content_type(&webp), "image/webp");
        assert_eq!(
            detect_content_type(b"plain text"),
            "application/octet-stream"
        );
    }

    #[test]
    fn detects_avif_and_heic() {
        let mut avif = vec![0, 0, 0, 0x1C];
        avif.extend_from_slice(b"ftypavif");
        assert_eq!(detect_content_type(&avif), "image/avif");
        let mut heic = vec![0, 0, 0, 0x1C];
        heic.extend_from_slice(b"ftypheic");
        assert_eq!(detect_content_type(&heic), "image/heic");
    }

    #[test]
    fn falls_back_to_extension() {
        assert_eq!(detect_content_type_from_name("a/b.webp"), "image/webp");
        assert_eq!(
            detect_content_type_from_name("no-extension"),
            "application/octet-stream"
        );
    }
}
