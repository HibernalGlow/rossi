//! 后台诊断。封面计入归档打开时间，其余样本与 Rosier 共用同一批散图。
use anyhow::{Context, Result, ensure};
use rossi_reader_engine::{BookHandle, ViewState, layout::Fit};
use std::{path::PathBuf, time::Instant};

#[global_allocator]
static ALLOC: mimalloc::MiMalloc = mimalloc::MiMalloc;

fn main() -> Result<()> {
    let mut args = std::env::args_os().skip(1).map(PathBuf::from);
    let archive = args.next().context("expected an archive and image paths")?;
    let files: Vec<_> = args.collect();
    let count = files.len();
    ensure!(count > 0, "missing image sequence");
    let start = Instant::now();
    let cover = BookHandle::open(archive)?;
    render(&cover, 0, start)?;
    drop(cover);
    let images = BookHandle::open_files(files)?;
    ensure!(images.page_count() == count, "lost samples");
    for page in 0..count {
        render(&images, page, Instant::now())?;
    }
    Ok(())
}

fn render(book: &BookHandle, page: usize, start: Instant) -> Result<()> {
    let mut state = ViewState::new(page, 1280, 800);
    state.fit = Fit::Original;
    let frame = book.render(state)?;
    let elapsed = start.elapsed().as_micros();
    let t = frame.timings;
    let (w, h) = (frame.base.width, frame.base.height);
    ensure!(
        (w, h) == frame.source_size,
        "expected native resolution, got {w}x{h}"
    );
    ensure!(frame.page == page && frame.detail.is_none(), "wrong frame");
    ensure!(
        frame.base.rgba.len() == w as usize * h as usize * 4,
        "bad RGBA length"
    );
    println!(
        "{} {} {w} {h} {elapsed} {} {} {}",
        frame.source_size.0, frame.source_size.1, t.read_us, t.decode_us, t.resize_us
    );
    Ok(())
}
