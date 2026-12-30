use anyhow::{Context, Result};
use image::{ImageBuffer, ImageFormat, Rgb, RgbImage};
use webp::Encoder;

pub(crate) fn segmentation_picture(
    img_data: Vec<u8>,
    chapter_id: i32,
    scramble_id: i32,
    url: &str,
) -> Result<Vec<u8>> {
    let format = image::guess_format(&img_data).context("Failed to guess image format")?;

    let picture_name = url
        .rsplit('/')
        .next()
        .and_then(|name| name.split('.').next())
        .unwrap_or("");
    let num = get_segmentation_num(chapter_id, scramble_id, picture_name);

    // 动图必须原样返回：下面这条路径是「解成一帧 → 重编码成静帧 WebP」，
    // 走到那一步动图就被**悄悄拍平**了 —— 用户看到一张不会动的图，且没有任何报错。
    // GIF 连容器都不用查（后缀即动图档，见 `animation` 模块注释）；
    // PNG / WebP 只有头部那么多字节要查。
    if format == ImageFormat::Gif || is_animated_container(&img_data) || num <= 1 {
        return Ok(img_data);
    }

    let src_img: RgbImage = image::load_from_memory(&img_data)
        .context("Failed to decode image")?
        .to_rgb8();

    let (width, height) = src_img.dimensions();
    let block_size = height / num as u32;
    let remainder = height % num as u32;

    let mut blocks = Vec::with_capacity(num as usize);
    for i in 0..num {
        let start = i as u32 * block_size;
        let end = if i == num - 1 {
            start + block_size + remainder
        } else {
            start + block_size
        };
        blocks.push((start, end));
    }

    let mut des_img: RgbImage = ImageBuffer::<Rgb<u8>, Vec<u8>>::new(width, height);
    rearrange_blocks_by_block(&src_img, &mut des_img, &blocks);

    let encoder = Encoder::from_rgb(&des_img, width, height);
    let webp_memory = encoder.encode(75.0);

    Ok(webp_memory.to_vec())
}

fn get_segmentation_num(eps_id: i32, scramble_id: i32, picture_name: &str) -> i32 {
    if eps_id < scramble_id {
        0
    } else if eps_id < 268850 {
        10
    } else if eps_id > 421926 {
        let s = format!("{}{}", eps_id, picture_name);
        let digest = md5::compute(s);
        let hash_str = format!("{:x}", digest);
        let last_char = hash_str.chars().last().unwrap() as u8;
        (last_char % 8) as i32 * 2 + 2
    } else {
        let s = format!("{}{}", eps_id, picture_name);
        let digest = md5::compute(s);
        let hash_str = format!("{:x}", digest);
        let last_char = hash_str.chars().last().unwrap() as u8;
        (last_char % 10) as i32 * 2 + 2
    }
}

fn rearrange_blocks_by_block(src: &RgbImage, dst: &mut RgbImage, blocks: &[(u32, u32)]) {
    let width = src.width() as usize;
    let row_bytes = width * 3;

    let src_raw = src.as_raw();
    let dst_raw: &mut [u8] = dst.as_mut();

    let mut y_pos = 0u32;

    for &(start, end) in blocks.iter().rev() {
        let block_height = (end - start) as usize;

        let src_begin = start as usize * row_bytes;
        let src_end = src_begin + block_height * row_bytes;

        let dst_begin = y_pos as usize * row_bytes;
        let dst_end = dst_begin + block_height * row_bytes;

        dst_raw[dst_begin..dst_end].copy_from_slice(&src_raw[src_begin..src_end]);

        y_pos += end - start;
    }
}

/// 轻量动图容器头嗅探（APNG / 动图 WebP），解除 `breeze-core -> wulfperl` 硬依赖。
///
/// 仅检查头部结构，不解码像素；字节不足时保守返回 `false`（按静图处理）。
pub(crate) fn is_animated_container(bytes: &[u8]) -> bool {
    apng_has_multiple_frames(bytes) || webp_has_animation(bytes)
}

fn apng_has_multiple_frames(bytes: &[u8]) -> bool {
    const PNG_SIG: &[u8; 8] = b"\x89PNG\r\n\x1a\n";
    if bytes.len() < 8 || &bytes[..8] != PNG_SIG {
        return false;
    }
    let mut pos = 8usize;
    while let Some(header) = bytes.get(pos..pos + 8) {
        let len = u32::from_be_bytes([header[0], header[1], header[2], header[3]]) as usize;
        let kind = &header[4..8];
        let payload_start = pos + 8;
        let Some(payload_end) = payload_start.checked_add(len) else {
            return false;
        };
        if kind == b"IDAT" || kind == b"IEND" {
            return false;
        }
        if kind == b"acTL" {
            let Some(payload) = bytes.get(payload_start..payload_end) else {
                return false;
            };
            if payload.len() >= 4 {
                let num_frames =
                    u32::from_be_bytes([payload[0], payload[1], payload[2], payload[3]]);
                return num_frames > 1;
            }
            return false;
        }
        pos = match payload_end.checked_add(4) {
            Some(next) => next,
            None => return false,
        };
    }
    false
}

fn webp_has_animation(bytes: &[u8]) -> bool {
    if bytes.len() < 12 || &bytes[..4] != b"RIFF" || &bytes[8..12] != b"WEBP" {
        return false;
    }
    let mut pos = 12usize;
    while let Some(header) = bytes.get(pos..pos + 8) {
        let kind = &header[..4];
        let len = u32::from_le_bytes([header[4], header[5], header[6], header[7]]) as usize;
        let payload_start = pos + 8;
        if kind == b"ANIM" || kind == b"ANMF" {
            return true;
        }
        if kind == b"VP8X" {
            if let Some(&flags) = bytes.get(payload_start)
                && (flags & 0x02) != 0
            {
                return true;
            }
        }
        let padded = len.saturating_add(len & 1);
        pos = match payload_start.checked_add(padded) {
            Some(next) => next,
            None => return false,
        };
    }
    false
}

#[cfg(test)]
mod tests {
    use super::is_animated_container;

    fn png_bytes(chunks: &[(&[u8; 4], &[u8])]) -> Vec<u8> {
        let mut out = b"\x89PNG\r\n\x1a\n".to_vec();
        for &(kind, payload) in chunks {
            out.extend_from_slice(&(payload.len() as u32).to_be_bytes());
            out.extend_from_slice(kind);
            out.extend_from_slice(payload);
            out.extend_from_slice(&[0; 4]);
        }
        out
    }

    fn webp_bytes(chunks: &[(&[u8; 4], &[u8])]) -> Vec<u8> {
        let mut body = Vec::new();
        for &(kind, payload) in chunks {
            body.extend_from_slice(kind);
            body.extend_from_slice(&(payload.len() as u32).to_le_bytes());
            body.extend_from_slice(payload);
            if payload.len() & 1 != 0 {
                body.push(0);
            }
        }
        let mut out = b"RIFF".to_vec();
        out.extend_from_slice(&((4 + body.len()) as u32).to_le_bytes());
        out.extend_from_slice(b"WEBP");
        out.extend_from_slice(&body);
        out
    }

    #[test]
    fn detects_apng_only_when_actl_precedes_idat_with_multiple_frames() {
        let anim = png_bytes(&[
            (b"IHDR", &[0; 13]),
            (b"gAMA", &[0; 4]),
            (b"acTL", &[0, 0, 0, 3, 0, 0, 0, 0]),
            (b"IDAT", &[1, 2, 3]),
        ]);
        assert!(is_animated_container(&anim));

        let single = png_bytes(&[
            (b"IHDR", &[0; 13]),
            (b"acTL", &[0, 0, 0, 1, 0, 0, 0, 0]),
            (b"IDAT", &[1, 2, 3]),
        ]);
        assert!(!is_animated_container(&single));

        let misplaced = png_bytes(&[
            (b"IHDR", &[0; 13]),
            (b"IDAT", &[1, 2, 3]),
            (b"acTL", &[0, 0, 0, 9, 0, 0, 0, 0]),
        ]);
        assert!(!is_animated_container(&misplaced));
        assert!(!is_animated_container(&anim[..12]));
    }

    #[test]
    fn detects_animated_webp_via_vp8x_or_anim() {
        let with_flag = webp_bytes(&[(b"VP8X", &[0x12, 0, 0, 0, 0, 0, 0, 0, 0, 0])]);
        assert!(is_animated_container(&with_flag));

        let with_anim = webp_bytes(&[
            (b"VP8X", &[0x00, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
            (b"ANIM", &[0; 6]),
        ]);
        assert!(is_animated_container(&with_anim));

        let still = webp_bytes(&[(b"VP8 ", &[0; 10])]);
        assert!(!is_animated_container(&still));
        assert!(!is_animated_container(&[]));
        assert!(!is_animated_container(b"not-a-webp"));
    }
}
