//! Run under --release for measurements. No window or frame presentation.
use anyhow::{Context, Result, ensure};
use rossi_reader_engine::{BookHandle, ViewState};
use std::time::Instant;

#[global_allocator]
static ALLOC: mimalloc::MiMalloc = mimalloc::MiMalloc;

#[cfg(unix)]
fn peak_bytes() -> i64 {
    let mut usage = std::mem::MaybeUninit::<libc::rusage>::uninit();
    // SAFETY: getrusage initializes the buffer on success.
    unsafe {
        if libc::getrusage(libc::RUSAGE_SELF, usage.as_mut_ptr()) != 0 {
            return -1;
        }
        usage.assume_init().ru_maxrss as i64 * if cfg!(target_os = "macos") { 1 } else { 1024 }
    }
}
#[cfg(not(unix))]
fn peak_bytes() -> i64 {
    -1
}

fn main() -> Result<()> {
    let mut args = std::env::args_os().skip(1);
    let path = args.next().context("usage: probe <archive> [page]")?;
    let page = args
        .next()
        .map(|n| n.to_string_lossy().parse())
        .transpose()?
        .unwrap_or(0);
    let book = BookHandle::open(path)?;
    println!(
        "pages={} debug={}",
        book.page_count(),
        cfg!(debug_assertions)
    );
    let mut view = ViewState::new(page, 1920, 1280);
    let mut original = None;
    for stage in ["first", "pan"] {
        if stage != "first" {
            view.visible = [0.2, 0.2, 0.4, 0.4];
        }
        let start = Instant::now();
        let frame = book.render(view)?;
        let elapsed = start.elapsed().as_micros();
        let t = frame.timings;
        ensure!(
            frame.base.rgba.len() == frame.base.width as usize * frame.base.height as usize * 4,
            "bad base"
        );
        println!(
            "{stage} source={:?} base={:?} detail={:?} read_us={} decode_us={} resize_us={} total_us={elapsed} peak_bytes={}",
            frame.source_size,
            (frame.base.width, frame.base.height),
            frame
                .detail
                .as_ref()
                .map(|d| (d.pixels.width, d.pixels.height)),
            t.read_us,
            t.decode_us,
            t.resize_us,
            peak_bytes()
        );
        ensure!(
            (frame.base.width, frame.base.height) == frame.source_size
                && frame.detail.is_none()
                && t.resize_us == 0,
            "expected the complete original"
        );
        if let Some(prev) = &original {
            ensure!(
                std::sync::Arc::ptr_eq(prev, &frame.base),
                "changed original allocation"
            );
            ensure!(t.decode_us == 0 && t.read_us == 0, "redecoded during pan");
        }
        original = Some(frame.base);
        if stage == "pan"
            && page + 1 < book.page_count()
            && std::env::var_os("READER_VERIFY_PREFETCH").is_some()
        {
            let start = Instant::now();
            while book.cache_stats().prefetched_page != Some(page + 1) {
                ensure!(
                    start.elapsed() < std::time::Duration::from_secs(5),
                    "prefetch timed out"
                );
                std::thread::sleep(std::time::Duration::from_millis(5));
            }
            let stats = book.cache_stats();
            println!("prefetch {stats:?}");
            ensure!(
                stats.full_bytes == original.as_ref().unwrap().byte_len()
                    && stats.scaled_bytes == 0
                    && stats.encoded_bytes <= 16 << 20,
                "unexpected cache size"
            );
            let weak = std::sync::Arc::downgrade(original.as_ref().unwrap());
            drop(original.take());
            book.cancel(frame.epoch);
            ensure!(
                weak.upgrade().is_none() && book.cache_stats() == Default::default(),
                "retained after cancel"
            );
            println!("cancel {:?}", book.cache_stats());
        }
    }
    Ok(())
}
