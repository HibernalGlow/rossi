//! 只在首个低频帧完整时刷新一次。复用最终画布和解码状态。
use crate::PagePixels;
use jxl::{
    bit_reader::BitReader,
    headers::{
        FileHeader, JxlHeader, Orientation,
        encodings::UnconditionalCoder,
        frame_header::{FrameHeader, FrameType},
        toc::{Toc, TocNonserialized},
    },
};

/// 仅探测裸码流。容器、ICC、动画、透明或小图继续按原路径解码。
pub(super) fn lf_end(bytes: &[u8]) -> Option<usize> {
    if !bytes.starts_with(&[0xff, 0x0a]) {
        return None;
    }
    let mut reader = BitReader::new(bytes);
    let file = FileHeader::read(&mut reader).ok()?;
    let meta = &file.image_metadata;
    let area = u64::from(file.size.xsize()) * u64::from(file.size.ysize());
    if !(4_000_000..=128_000_000).contains(&area)
        || meta.orientation != Orientation::Identity
        || !meta.xyb_encoded
        || meta.animation.is_some()
        || meta.preview.is_some()
        || !meta.extra_channel_info.is_empty()
        || meta.color_encoding.want_icc
    {
        return None;
    }
    reader.jump_to_byte_boundary().ok()?;
    let ns = file.frame_header_nonserialized();
    let mut header = FrameHeader::read_unconditional(&(), &mut reader, &ns).ok()?;
    if header.frame_type != FrameType::LFFrame || header.lf_level != 1 {
        return None;
    }
    header.postprocess(&ns);
    let count = header.num_toc_entries();
    if count > 65536 {
        return None;
    }
    let toc = Toc::read_unconditional(
        &(),
        &mut reader,
        &TocNonserialized {
            num_entries: count as u32,
        },
    )
    .ok()?;
    reader.jump_to_byte_boundary().ok()?;
    let offset = usize::try_from(reader.total_bits_read() / 8).ok()?;
    let end = toc
        .entries
        .iter()
        .try_fold(offset, |n, &size| n.checked_add(size as usize))?;
    (end > offset && end < bytes.len()).then_some(end)
}

/// jxl-rs 把 LF 放大 8 倍写入最终画布。每块只上传一个像素，末尾不足 8 的块也保留。
pub(super) fn compact(buf: &[u8], width: u32, height: u32) -> Option<PagePixels> {
    let mut rgba = Vec::with_capacity(width.div_ceil(8) as usize * height.div_ceil(8) as usize * 4);
    for y in (0..height as usize).step_by(8) {
        let row = (y + 4).min(height as usize - 1) * width as usize;
        for x in (0..width as usize).step_by(8) {
            let pos = 4 * (row + (x + 4).min(width as usize - 1));
            // 无 alpha 的 LF 由解码器写入 255，未渲染的区域保持初始化的 0。
            if buf[pos + 3] != 255 {
                return None;
            }
            rgba.extend_from_slice(&buf[pos..pos + 4]);
        }
    }
    Some(PagePixels {
        width: width.div_ceil(8),
        height: height.div_ceil(8),
        source_width: width,
        source_height: height,
        rgba,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn incomplete_or_non_jxl_has_no_boundary() {
        for bytes in [&[][..], &[0xff, 0xa], &[0xff, 0xa, 0x00, 0x20], b"RIFF"] {
            assert_eq!(lf_end(bytes), None);
        }
    }
    #[test]
    fn edges_and_incomplete_coverage() {
        let mut buf = vec![255; 9 * 11 * 4];
        let p = compact(&buf, 9, 11).unwrap();
        assert_eq!(
            (
                p.width,
                p.height,
                p.source_width,
                p.source_height,
                p.rgba.len()
            ),
            (2, 2, 9, 11, 16)
        );
        *buf.last_mut().unwrap() = 0;
        assert!(compact(&buf, 9, 11).is_none());
    }
}
