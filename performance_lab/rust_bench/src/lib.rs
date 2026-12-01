//! Pure Rust compute kernels + C-ABI exports + Rossi comic-reader workload benchmarks.

use std::collections::HashMap;
use std::fs::File;
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::Path;
use std::slice;

#[inline(never)]
pub fn rust_sort_filter(values: &[i32]) -> usize {
    let mut filtered: Vec<i32> = values
        .iter()
        .copied()
        .filter(|&v| (v & 1) == 0 && v > 250_000)
        .collect();
    filtered.sort_unstable();
    filtered.len()
}

#[inline(never)]
pub fn rust_map_lookup(map: &HashMap<i32, i32>, queries: &[i32]) -> i64 {
    let mut hits: i64 = 0;
    for &q in queries {
        if let Some(&v) = map.get(&q) {
            hits += v as i64;
        }
    }
    hits
}

#[inline(never)]
pub fn rust_rgba_luma_sum(rgba: &[u8]) -> u64 {
    let mut sum: u64 = 0;
    for px in rgba.chunks_exact(4) {
        sum += ((px[0] as u64 * 77 + px[1] as u64 * 150 + px[2] as u64 * 29) >> 8) as u64;
    }
    sum
}

#[inline(never)]
pub fn rust_vector_sum(values: &[i32]) -> i64 {
    let mut sum: i64 = 0;
    for &v in values {
        sum += v as i64;
    }
    sum
}

#[inline(never)]
pub fn rust_json_scan_items(raw: &[u8]) -> usize {
    let needle = b"\"id\":";
    let mut count = 0usize;
    let mut i = 0usize;
    while i + needle.len() <= raw.len() {
        if &raw[i..i + needle.len()] == needle {
            count += 1;
            i += needle.len();
        } else {
            i += 1;
        }
    }
    count
}

// ── Rossi 漫画阅读器专项压测内核（零外部依赖，可 100% 离线复现）──

/// 构造一个符合标准 ZIP 格式（Stored）的合成 500 页 CBZ 文件，返回各页数据区偏移与长度。
pub fn create_synthetic_cbz(path: &Path, page_count: usize, payload_len: usize) -> Vec<(u64, u64)> {
    let mut file = File::create(path).expect("create synthetic cbz");
    let mut offsets = Vec::with_capacity(page_count);
    let mut central_dir: Vec<u8> = Vec::with_capacity(page_count * 64);

    let mut payload = vec![0u8; payload_len];
    for (i, b) in payload.iter_mut().enumerate() {
        *b = (i.wrapping_mul(31) ^ 0xA5) as u8;
    }

    let mut cursor: u64 = 0;
    for i in 0..page_count {
        let name = format!("page_{:04}.jpg", i + 1);
        let name_bytes = name.as_bytes();
        let local_header_offset = cursor as u32;

        // Local file header (30 bytes + name)
        let mut lfh = [0u8; 30];
        lfh[0..4].copy_from_slice(&0x04034b50u32.to_le_bytes());
        lfh[4..6].copy_from_slice(&20u16.to_le_bytes());
        lfh[18..22].copy_from_slice(&(payload_len as u32).to_le_bytes());
        lfh[22..26].copy_from_slice(&(payload_len as u32).to_le_bytes());
        lfh[26..28].copy_from_slice(&(name_bytes.len() as u16).to_le_bytes());
        file.write_all(&lfh).unwrap();
        file.write_all(name_bytes).unwrap();
        cursor += 30 + name_bytes.len() as u64;

        let data_start = cursor;
        payload[0] = (i & 0xFF) as u8;
        file.write_all(&payload).unwrap();
        cursor += payload_len as u64;
        offsets.push((data_start, payload_len as u64));

        // Central directory header (46 bytes + name)
        let mut cdh = [0u8; 46];
        cdh[0..4].copy_from_slice(&0x02014b50u32.to_le_bytes());
        cdh[4..6].copy_from_slice(&20u16.to_le_bytes());
        cdh[6..8].copy_from_slice(&20u16.to_le_bytes());
        cdh[20..24].copy_from_slice(&(payload_len as u32).to_le_bytes());
        cdh[24..28].copy_from_slice(&(payload_len as u32).to_le_bytes());
        cdh[28..30].copy_from_slice(&(name_bytes.len() as u16).to_le_bytes());
        cdh[42..46].copy_from_slice(&local_header_offset.to_le_bytes());
        central_dir.extend_from_slice(&cdh);
        central_dir.extend_from_slice(name_bytes);
    }

    let cd_offset = cursor as u32;
    let cd_size = central_dir.len() as u32;
    file.write_all(&central_dir).unwrap();

    // End of central directory (22 bytes)
    let mut eocd = [0u8; 22];
    eocd[0..4].copy_from_slice(&0x06054b50u32.to_le_bytes());
    eocd[8..10].copy_from_slice(&(page_count as u16).to_le_bytes());
    eocd[10..12].copy_from_slice(&(page_count as u16).to_le_bytes());
    eocd[12..16].copy_from_slice(&cd_size.to_le_bytes());
    eocd[16..20].copy_from_slice(&cd_offset.to_le_bytes());
    file.write_all(&eocd).unwrap();
    file.flush().unwrap();

    offsets
}

/// 旧路径模拟：每页重新打开 ZIP、定位 EOCD、解析全量中央目录，再读取目标页。
#[inline(never)]
pub fn rust_cbz_reopen_parse_cd_read(path: &Path, target_index: usize) -> u64 {
    let mut file = File::open(path).unwrap();
    let len = file.metadata().unwrap().len();
    file.seek(SeekFrom::Start(len - 22)).unwrap();
    let mut eocd = [0u8; 22];
    file.read_exact(&mut eocd).unwrap();
    let count = u16::from_le_bytes([eocd[10], eocd[11]]) as usize;
    let cd_size = u32::from_le_bytes([eocd[12], eocd[13], eocd[14], eocd[15]]) as usize;
    let cd_offset = u32::from_le_bytes([eocd[16], eocd[17], eocd[18], eocd[19]]) as u64;

    file.seek(SeekFrom::Start(cd_offset)).unwrap();
    let mut cd = vec![0u8; cd_size];
    file.read_exact(&mut cd).unwrap();

    let mut pos = 0usize;
    let mut target_lfh = 0u64;
    let mut target_size = 0usize;
    for i in 0..count {
        let name_len = u16::from_le_bytes([cd[pos + 28], cd[pos + 29]]) as usize;
        let extra_len = u16::from_le_bytes([cd[pos + 30], cd[pos + 31]]) as usize;
        let comment_len = u16::from_le_bytes([cd[pos + 32], cd[pos + 33]]) as usize;
        if i == target_index {
            target_size =
                u32::from_le_bytes([cd[pos + 20], cd[pos + 21], cd[pos + 22], cd[pos + 23]])
                    as usize;
            target_lfh =
                u32::from_le_bytes([cd[pos + 42], cd[pos + 43], cd[pos + 44], cd[pos + 45]]) as u64;
        }
        pos += 46 + name_len + extra_len + comment_len;
    }

    file.seek(SeekFrom::Start(target_lfh)).unwrap();
    let mut lfh = [0u8; 30];
    file.read_exact(&mut lfh).unwrap();
    let lfh_name_len = u16::from_le_bytes([lfh[26], lfh[27]]) as u64;
    let lfh_extra_len = u16::from_le_bytes([lfh[28], lfh[29]]) as u64;
    file.seek(SeekFrom::Current((lfh_name_len + lfh_extra_len) as i64))
        .unwrap();
    let mut buf = vec![0u8; target_size];
    file.read_exact(&mut buf).unwrap();
    buf.iter().take(64).map(|&b| b as u64).sum()
}

/// 新路径（`ZipEntryOffset`）：不常驻句柄，但免 EOCD 与中央目录解析，直接按偏移读取。
#[inline(never)]
pub fn rust_cbz_offset_direct_read(path: &Path, data_start: u64, size: u64) -> u64 {
    let mut file = File::open(path).unwrap();
    file.seek(SeekFrom::Start(data_start)).unwrap();
    let mut buf = vec![0u8; size as usize];
    file.read_exact(&mut buf).unwrap();
    buf.iter().take(64).map(|&b| b as u64).sum()
}

/// 旧路径模拟：4x 超分 tile 单线程标量融合（768x768）。
#[inline(never)]
pub fn rust_tile_merge_scalar(
    out: &mut [u8],
    weights: &mut [f32],
    raw: &[f32],
    w: usize,
    h: usize,
) -> u64 {
    let plane = w * h;
    for dy in 0..h {
        let wy = ((dy.min(h - 1 - dy) as f32) / 32.0).clamp(1e-4, 1.0);
        let row_off = dy * w;
        for dx in 0..w {
            let wx = ((dx.min(w - 1 - dx) as f32) / 32.0).clamp(1e-4, 1.0);
            let weight = wy * wx;
            let idx = row_off + dx;
            let old_w = weights[idx];
            let new_w = old_w + weight;
            let inv_new = 1.0 / new_w;
            let p = idx * 3;
            out[p] = ((out[p] as f32 * old_w + raw[idx].clamp(0.0, 1.0) * 255.0 * weight)
                * inv_new) as u8;
            out[p + 1] = ((out[p + 1] as f32 * old_w
                + raw[plane + idx].clamp(0.0, 1.0) * 255.0 * weight)
                * inv_new) as u8;
            out[p + 2] = ((out[p + 2] as f32 * old_w
                + raw[2 * plane + idx].clamp(0.0, 1.0) * 255.0 * weight)
                * inv_new) as u8;
            weights[idx] = new_w;
        }
    }
    out[0] as u64 + out[out.len() - 1] as u64
}

/// 新路径模拟：4x 超分 tile 按行多核并行融合（768x768，4 线程）。
#[inline(never)]
pub fn rust_tile_merge_parallel(
    out: &mut [u8],
    weights: &mut [f32],
    raw: &[f32],
    w: usize,
    h: usize,
) -> u64 {
    let threads = 4usize;
    let rows_per = h.div_ceil(threads);
    let plane = w * h;
    std::thread::scope(|s| {
        let mut out_rest = &mut *out;
        let mut weight_rest = &mut *weights;
        for t in 0..threads {
            let y0 = t * rows_per;
            if y0 >= h {
                break;
            }
            let rows = rows_per.min(h - y0);
            let (out_chunk, o_next) = out_rest.split_at_mut(rows * w * 3);
            let (w_chunk, w_next) = weight_rest.split_at_mut(rows * w);
            out_rest = o_next;
            weight_rest = w_next;
            s.spawn(move || {
                for local_y in 0..rows {
                    let dy = y0 + local_y;
                    let wy = ((dy.min(h - 1 - dy) as f32) / 32.0).clamp(1e-4, 1.0);
                    let global_row = dy * w;
                    let local_row = local_y * w;
                    for dx in 0..w {
                        let wx = ((dx.min(w - 1 - dx) as f32) / 32.0).clamp(1e-4, 1.0);
                        let weight = wy * wx;
                        let l_idx = local_row + dx;
                        let g_idx = global_row + dx;
                        let old_w = w_chunk[l_idx];
                        let new_w = old_w + weight;
                        let inv_new = 1.0 / new_w;
                        let p = l_idx * 3;
                        out_chunk[p] = ((out_chunk[p] as f32 * old_w
                            + raw[g_idx].clamp(0.0, 1.0) * 255.0 * weight)
                            * inv_new) as u8;
                        out_chunk[p + 1] = ((out_chunk[p + 1] as f32 * old_w
                            + raw[plane + g_idx].clamp(0.0, 1.0) * 255.0 * weight)
                            * inv_new) as u8;
                        out_chunk[p + 2] = ((out_chunk[p + 2] as f32 * old_w
                            + raw[2 * plane + g_idx].clamp(0.0, 1.0) * 255.0 * weight)
                            * inv_new) as u8;
                        w_chunk[l_idx] = new_w;
                    }
                }
            });
        }
    });
    out[0] as u64 + out[out.len() - 1] as u64
}

#[unsafe(no_mangle)]
pub extern "C" fn perf_empty_call() -> i32 {
    0
}

#[unsafe(no_mangle)]
pub extern "C" fn perf_scalar_add(a: i64, b: i64) -> i64 {
    a.wrapping_add(b)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn perf_sum_i32_vec(ptr: *const i32, len: usize) -> i64 {
    if ptr.is_null() || len == 0 {
        return 0;
    }
    let data = unsafe { slice::from_raw_parts(ptr, len) };
    rust_vector_sum(data)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn perf_process_payload_bytes(ptr: *const u8, len: usize) -> u64 {
    if ptr.is_null() || len == 0 {
        return 0;
    }
    let data = unsafe { slice::from_raw_parts(ptr, len) };
    let mut acc: u64 = 0;
    for &b in data {
        acc = acc.wrapping_add(b as u64);
    }
    acc
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn perf_rgba_luma_mean(ptr: *const u8, len: usize) -> u64 {
    if ptr.is_null() || len == 0 {
        return 0;
    }
    let data = unsafe { slice::from_raw_parts(ptr, len) };
    rust_rgba_luma_sum(data)
}
