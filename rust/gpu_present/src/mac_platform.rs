// 本文件由 lib.rs 的内联模块 `mac_platform { … }` 搬出并加固：
// 1. 所有 `extern "C"` 入口均包一层 `catch_unwind`，防止任何 Rust panic 跨 FFI 边界导致进程 abort；
// 2. 新增 `rossi_gpu_present_trim_memory` 响应 macOS 系统内存压力；
// 3. 新增 `rossi_gpu_present_acquire_page_pixels` / `rossi_gpu_present_release_page_pixels`
//    供 macOS 原生 Swift + Metal (`CVMetalTextureCache`) 零拷贝直写 `CVPixelBuffer`。
use std::ffi::c_void;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::Path;
use std::sync::{Arc, Mutex, MutexGuard};
use std::thread::JoinHandle;

use wulfperl::decode::PagePixels;

use super::mac_presenter::MacPresenter;

pub const STATE_LOADING: i32 = 0;
pub const STATE_READY: i32 = 1;
pub const STATE_FAILED: i32 = 2;

/// 零拷贝像素借出 C ABI 输出槽位长度（11 个 u64，彻底规避跨语言结构体对齐差异）：
/// [0]=rgba_ptr, [1]=width, [2]=height, [3]=source_width, [4]=source_height,
/// [5]=owner_handle, [6]=epoch, [7]=used_enhanced, [8]=decode_hit, [9]=decode_ms_bits,
/// [10]=is_luma8 (1=R8Unorm 单通道灰阶, 0=RGBA8)
pub const BORROWED_PIXELS_WORDS: usize = 11;

enum Slot {
    Loading,
    Ready(Box<MacPresenter>),
    Failed(String),
}

pub struct GpuPresenter {
    slot: Arc<Mutex<Slot>>,
    worker: Mutex<Option<JoinHandle<()>>>,
}

fn lock_slot(slot: &Mutex<Slot>) -> MutexGuard<'_, Slot> {
    slot.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

fn write_err(buf: *mut u8, len: usize, message: &str) {
    if buf.is_null() || len == 0 {
        return;
    }
    let bytes = message.as_bytes();
    let copy_len = bytes.len().min(len - 1);
    unsafe {
        std::ptr::copy_nonoverlapping(bytes.as_ptr(), buf, copy_len);
        *buf.add(copy_len) = 0;
    }
}

unsafe fn borrow<'a>(ptr: *mut c_void) -> Option<&'a GpuPresenter> {
    if ptr.is_null() {
        None
    } else {
        Some(&*(ptr as *const GpuPresenter))
    }
}

fn ffi_guard_i32<F: FnOnce() -> i32>(err_buf: *mut u8, err_len: usize, fallback: i32, f: F) -> i32 {
    match catch_unwind(AssertUnwindSafe(f)) {
        Ok(code) => code,
        Err(_) => {
            write_err(err_buf, err_len, "Rust GPU 呈现器内部异常（已安全拦截）");
            fallback
        }
    }
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_create(
    width: u32,
    height: u32,
    err_buf: *mut u8,
    err_len: usize,
) -> *mut c_void {
    match catch_unwind(AssertUnwindSafe(|| {
        let slot = Arc::new(Mutex::new(Slot::Loading));
        let slot_clone = slot.clone();

        let worker = match std::thread::Builder::new()
            .name("rossi-gpu-present-mac-init".to_string())
            .spawn(move || {
                let res = catch_unwind(AssertUnwindSafe(|| MacPresenter::new(width, height)));
                let mut guard = lock_slot(&slot_clone);
                match res {
                    Ok(Ok(p)) => *guard = Slot::Ready(Box::new(p)),
                    Ok(Err(e)) => *guard = Slot::Failed(format!("MacPresenter 初始化失败: {e:#}")),
                    Err(_) => *guard = Slot::Failed("MacPresenter 初始化 panic".to_string()),
                }
            }) {
            Ok(h) => Some(h),
            Err(e) => {
                let mut guard = lock_slot(&slot);
                *guard = Slot::Failed(format!("启动初始化线程失败: {e}"));
                None
            }
        };

        let holder = Box::new(GpuPresenter {
            slot,
            worker: Mutex::new(worker),
        });
        Box::into_raw(holder) as *mut c_void
    })) {
        Ok(ptr) => ptr,
        Err(_) => {
            write_err(err_buf, err_len, "创建 GPU 呈现器时发生异常");
            std::ptr::null_mut()
        }
    }
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_status(
    presenter: *mut c_void,
    err_buf: *mut u8,
    err_len: usize,
) -> i32 {
    ffi_guard_i32(err_buf, err_len, STATE_FAILED, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            write_err(err_buf, err_len, "presenter 指针为空");
            return STATE_FAILED;
        };
        let guard = lock_slot(&holder.slot);
        match &*guard {
            Slot::Loading => STATE_LOADING,
            Slot::Ready(_) => STATE_READY,
            Slot::Failed(msg) => {
                write_err(err_buf, err_len, msg);
                STATE_FAILED
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_open(
    presenter: *mut c_void,
    path_utf8: *const u8,
    path_len: usize,
    err_buf: *mut u8,
    err_len: usize,
) -> i32 {
    ffi_guard_i32(err_buf, err_len, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            write_err(err_buf, err_len, "presenter 指针为空");
            return -1;
        };
        if path_utf8.is_null() || path_len == 0 {
            write_err(err_buf, err_len, "path 为空");
            return -1;
        }
        let path_str =
            match std::str::from_utf8(unsafe { std::slice::from_raw_parts(path_utf8, path_len) }) {
                Ok(s) => s,
                Err(e) => {
                    write_err(err_buf, err_len, &format!("path 不是合法的 UTF-8: {e}"));
                    return -1;
                }
            };

        let mut guard = lock_slot(&holder.slot);
        let Slot::Ready(inner) = &mut *guard else {
            write_err(err_buf, err_len, "呈现器尚未就绪");
            return -1;
        };

        match inner.open(Path::new(path_str)) {
            Ok(count) => count as i32,
            Err(e) => {
                write_err(err_buf, err_len, &format!("{e:#}"));
                -1
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_prepare(
    presenter: *mut c_void,
    index: u32,
    target_width: u32,
    target_height: u32,
    err_buf: *mut u8,
    err_len: usize,
) -> i32 {
    ffi_guard_i32(err_buf, err_len, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            write_err(err_buf, err_len, "presenter 指针为空");
            return -1;
        };
        let mut guard = lock_slot(&holder.slot);
        let Slot::Ready(inner) = &mut *guard else {
            write_err(err_buf, err_len, "呈现器尚未就绪");
            return -1;
        };
        match inner.prepare(index as usize, target_width, target_height) {
            Ok(()) => 0,
            Err(e) => {
                write_err(err_buf, err_len, &format!("{e:#}"));
                -1
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_show_into_buffer(
    presenter: *mut c_void,
    index: u32,
    dst_ptr: *mut u8,
    dst_stride: usize,
    target_width: u32,
    target_height: u32,
    err_buf: *mut u8,
    err_len: usize,
) -> i32 {
    ffi_guard_i32(err_buf, err_len, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            write_err(err_buf, err_len, "presenter 指针为空");
            return -1;
        };
        let mut guard = lock_slot(&holder.slot);
        let Slot::Ready(inner) = &mut *guard else {
            write_err(err_buf, err_len, "呈现器尚未就绪");
            return -1;
        };

        match inner.show_into_buffer(
            index as usize,
            dst_ptr,
            dst_stride,
            target_width,
            target_height,
        ) {
            Ok(()) => 0,
            Err(e) => {
                write_err(err_buf, err_len, &format!("{e:#}"));
                -1
            }
        }
    })
}

/// 为 macOS 原生 Swift/Metal 零拷贝呈现路径借出全分辨率无损解码像素。
/// 成功返回 0，调用方用完后必须调用 `rossi_gpu_present_release_page_pixels(owner_handle)`。
#[no_mangle]
pub extern "C" fn rossi_gpu_present_acquire_page_pixels(
    presenter: *mut c_void,
    index: u32,
    target_width: u32,
    target_height: u32,
    mark_current: i32,
    out_words: *mut u64,
    out_words_len: usize,
    err_buf: *mut u8,
    err_len: usize,
) -> i32 {
    rossi_gpu_present_acquire_page_pixels_progressive(
        presenter,
        index,
        target_width,
        target_height,
        mark_current,
        out_words,
        out_words_len,
        err_buf,
        err_len,
        None,
        std::ptr::null_mut(),
    )
}

/// 可选前台预览。回调在当前线程同步执行，借用到返回为止（owner=0）。
/// 此时仍持有呈现器锁，回调不得重入。最终结果的所有权与原 ABI 相同。
#[no_mangle]
pub extern "C" fn rossi_gpu_present_acquire_page_pixels_progressive(
    presenter: *mut c_void,
    index: u32,
    target_width: u32,
    target_height: u32,
    mark_current: i32,
    out_words: *mut u64,
    out_words_len: usize,
    err_buf: *mut u8,
    err_len: usize,
    on_preview: Option<extern "C" fn(*mut c_void, *const u64, usize)>,
    context: *mut c_void,
) -> i32 {
    ffi_guard_i32(err_buf, err_len, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            write_err(err_buf, err_len, "presenter 指针为空");
            return -1;
        };
        if out_words.is_null() || out_words_len < BORROWED_PIXELS_WORDS {
            write_err(err_buf, err_len, "out_words 缓冲不足");
            return -1;
        }
        let mut guard = lock_slot(&holder.slot);
        let Slot::Ready(inner) = &mut *guard else {
            write_err(err_buf, err_len, "呈现器尚未就绪");
            return -1;
        };
        let mut emit = |pixels: &PagePixels, epoch: u64| {
            if let Some(callback) = on_preview {
                let words: [u64; BORROWED_PIXELS_WORDS] = [
                    pixels.rgba.as_ptr() as usize as u64,
                    pixels.width.into(),
                    pixels.height.into(),
                    pixels.source_width.into(),
                    pixels.source_height.into(),
                    0,
                    epoch,
                    0,
                    0,
                    0,
                    0,
                ];
                callback(context, words.as_ptr(), words.len());
            }
        };
        match inner.acquire_page_pixels(
            index as usize,
            target_width,
            target_height,
            mark_current != 0,
            if on_preview.is_some() {
                Some(&mut emit)
            } else {
                None
            },
        ) {
            Ok((pixels, epoch, used_enhanced, decode_hit, decode_ms)) => {
                let rgba_ptr = pixels.rgba.as_ptr() as usize as u64;
                let width = u64::from(pixels.width);
                let height = u64::from(pixels.height);
                let source_width = u64::from(pixels.source_width);
                let source_height = u64::from(pixels.source_height);
                let is_luma8 = if pixels.is_luma8() { 1u64 } else { 0u64 };
                let owner_handle = Arc::into_raw(pixels) as usize as u64;
                let out =
                    unsafe { std::slice::from_raw_parts_mut(out_words, BORROWED_PIXELS_WORDS) };
                out[0] = rgba_ptr;
                out[1] = width;
                out[2] = height;
                out[3] = source_width;
                out[4] = source_height;
                out[5] = owner_handle;
                out[6] = epoch;
                out[7] = if used_enhanced { 1 } else { 0 };
                out[8] = if decode_hit { 1 } else { 0 };
                out[9] = decode_ms.to_bits();
                out[10] = is_luma8;
                0
            }
            Err(e) => {
                write_err(err_buf, err_len, &format!("{e:#}"));
                -1
            }
        }
    })
}

/// 归还 `rossi_gpu_present_acquire_page_pixels` 借出的 `Arc<PagePixels>` 引用计数。
#[no_mangle]
pub extern "C" fn rossi_gpu_present_release_page_pixels(owner_handle: *const c_void) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if owner_handle.is_null() {
            return;
        }
        unsafe {
            let _ = Arc::from_raw(owner_handle as *const PagePixels);
        }
    }));
}

/// 响应 macOS 系统内存压力信号（level: 1 = warning, 2 = critical）。
#[no_mangle]
pub extern "C" fn rossi_gpu_present_trim_memory(presenter: *mut c_void, level: i32) -> i32 {
    ffi_guard_i32(std::ptr::null_mut(), 0, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            return -1;
        };
        let mut guard = lock_slot(&holder.slot);
        let Slot::Ready(inner) = &mut *guard else {
            return -1;
        };
        inner.trim_memory(level);
        0
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_resize(
    presenter: *mut c_void,
    width: u32,
    height: u32,
    err_buf: *mut u8,
    err_len: usize,
) -> i32 {
    ffi_guard_i32(err_buf, err_len, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            write_err(err_buf, err_len, "presenter 指针为空");
            return -1;
        };
        let mut guard = lock_slot(&holder.slot);
        let Slot::Ready(inner) = &mut *guard else {
            write_err(err_buf, err_len, "呈现器尚未就绪");
            return -1;
        };
        match inner.resize(width, height) {
            Ok(()) => 0,
            Err(e) => {
                write_err(err_buf, err_len, &format!("{e:#}"));
                -1
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_set_prefetch(presenter: *mut c_void, enabled: i32) -> i32 {
    ffi_guard_i32(std::ptr::null_mut(), 0, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            return -1;
        };
        let guard = lock_slot(&holder.slot);
        if let Slot::Ready(inner) = &*guard {
            inner.set_prefetch(enabled != 0);
            0
        } else {
            -1
        }
    })
}

/// 动态更新 GPU 重采样滤波器、线性光 mip 降采样与灰阶 ICC TRC Gamma 配置。
/// - `filter_mode`: 1 = Lanczos3, 2 = Anime4K, 3 = AreaBox
/// - `linear_light_mipmaps`: 非 0 启用物理线性光 mip 降采样
/// - `luma_trc_gamma_x100`: `<= 0` 为直通；例如 `220` 表示 Gamma 2.2、`180` 表示 Gamma 1.8
#[no_mangle]
pub extern "C" fn rossi_gpu_present_set_resample_config(
    presenter: *mut c_void,
    filter_mode: i32,
    linear_light_mipmaps: i32,
    luma_trc_gamma_x100: i32,
) -> i32 {
    ffi_guard_i32(std::ptr::null_mut(), 0, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            return -1;
        };
        let mut guard = lock_slot(&holder.slot);
        if let Slot::Ready(inner) = &mut *guard {
            let filter = crate::wgpu_resampler::ResampleFilter::from_mode_i32(filter_mode);
            let luma_trc_gamma = if luma_trc_gamma_x100 > 0 {
                luma_trc_gamma_x100 as f32 / 100.0
            } else {
                0.0
            };
            inner.set_resample_config(
                filter,
                crate::wgpu_resampler::ResampleColorConfig {
                    linear_light_mipmaps: linear_light_mipmaps != 0,
                    luma_trc_gamma,
                },
            );
            0
        } else {
            -1
        }
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_generation(presenter: *mut c_void) -> u64 {
    catch_unwind(AssertUnwindSafe(|| {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            return 0;
        };
        let guard = lock_slot(&holder.slot);
        if let Slot::Ready(inner) = &*guard {
            inner.generation()
        } else {
            0
        }
    }))
    .unwrap_or(0)
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_set_original_preview(
    presenter: *mut c_void,
    active: i32,
) -> i32 {
    ffi_guard_i32(std::ptr::null_mut(), 0, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            return -1;
        };
        let guard = lock_slot(&holder.slot);
        if let Slot::Ready(inner) = &*guard {
            inner.set_original_preview(active != 0);
            0
        } else {
            -1
        }
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_set_enhanced_image(
    presenter: *mut c_void,
    index: u32,
    path_utf8: *const u8,
    path_len: usize,
    target_width: u32,
    target_height: u32,
    err_buf: *mut u8,
    err_len: usize,
) -> i32 {
    ffi_guard_i32(err_buf, err_len, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            write_err(err_buf, err_len, "presenter 指针为空");
            return -1;
        };
        if path_utf8.is_null() || path_len == 0 {
            write_err(err_buf, err_len, "path 为空");
            return -1;
        }
        let path_str =
            match std::str::from_utf8(unsafe { std::slice::from_raw_parts(path_utf8, path_len) }) {
                Ok(s) => s,
                Err(e) => {
                    write_err(err_buf, err_len, &format!("path 不是合法的 UTF-8: {e}"));
                    return -1;
                }
            };

        // ── ① 锁外：读盘 + 解码 ──
        let pixels = match std::fs::read(path_str) {
            Ok(bytes) => match wulfperl::decode::decode_rgba(&bytes) {
                Ok(pixels) => {
                    eprintln!(
                        "[Rossi GPU] set_enhanced_image: index={}, path={}, file_bytes={}, decoded={}x{}, source={}x{}",
                        index,
                        path_str,
                        bytes.len(),
                        pixels.width,
                        pixels.height,
                        pixels.source_width,
                        pixels.source_height,
                    );
                    Arc::new(pixels)
                }
                Err(e) => {
                    write_err(err_buf, err_len, &format!("解码超分图失败: {e:#}"));
                    return -1;
                }
            },
            Err(e) => {
                write_err(err_buf, err_len, &format!("读取超分图失败: {e}"));
                return -1;
            }
        };

        // ── ② 持锁：装进缓存（顺带按视口尺寸预渲染一帧）──
        let mut guard = lock_slot(&holder.slot);
        let Slot::Ready(inner) = &mut *guard else {
            write_err(err_buf, err_len, "呈现器尚未就绪");
            return -1;
        };

        match inner.set_enhanced_pixels(index as usize, pixels, target_width, target_height) {
            Ok(()) => 0,
            Err(e) => {
                write_err(err_buf, err_len, &format!("{e:#}"));
                -1
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_stats(presenter: *mut c_void, buf: *mut u8, len: usize) -> i32 {
    ffi_guard_i32(std::ptr::null_mut(), 0, -1, || {
        let Some(holder) = (unsafe { borrow(presenter) }) else {
            return -1;
        };
        if buf.is_null() || len == 0 {
            return -1;
        }
        let guard = lock_slot(&holder.slot);
        let json = match &*guard {
            Slot::Ready(inner) => inner.stats_json(),
            Slot::Loading => "{\"state\":\"loading\"}".to_string(),
            Slot::Failed(msg) => format!(
                "{{\"state\":\"failed\",\"error\":\"{}\"}}",
                msg.replace('"', "\\\"")
            ),
        };
        let bytes = json.as_bytes();
        let count = bytes.len().min(len - 1);
        unsafe {
            std::ptr::copy_nonoverlapping(bytes.as_ptr(), buf, count);
            *buf.add(count) = 0;
        }
        count as i32
    })
}

#[no_mangle]
pub extern "C" fn rossi_gpu_present_destroy(presenter: *mut c_void) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if presenter.is_null() {
            return;
        }
        let holder = unsafe { Box::from_raw(presenter as *mut GpuPresenter) };
        let worker_handle = holder.worker.lock().ok().and_then(|mut w| w.take());
        if let Some(h) = worker_handle {
            let _ = h.join();
        }
    }));
}
