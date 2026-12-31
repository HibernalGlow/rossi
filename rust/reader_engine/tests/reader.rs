use rossi_reader_engine::{layout::*, *};
use std::{
    io::Write,
    path::PathBuf,
    time::{Duration, Instant},
};

fn fixture(name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("../wulfperl/tests/data/avif")
        .join(name)
}
fn archive() -> (tempfile::TempDir, PathBuf) {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("pages.cbz");
    let mut z = zip::ZipWriter::new(std::fs::File::create(&path).unwrap());
    for (name, value) in [("10.png", 2), ("2.png", 1)] {
        z.start_file(name, zip::write::SimpleFileOptions::default())
            .unwrap();
        let mut data = std::io::Cursor::new(Vec::new());
        let img =
            image::RgbaImage::from_fn(120, 60, |x, y| image::Rgba([x as u8, y as u8, value, 255]));
        img.write_to(&mut data, image::ImageFormat::Png).unwrap();
        z.write_all(&data.into_inner()).unwrap();
    }
    z.finish().unwrap();
    (dir, path)
}

// Rosier archive.rs, book::pages / read_picture_at, viewer::full_picture.
#[test]
fn cbz_random_access_tiers_cut_and_release() {
    let (_dir, path) = archive();
    let book = BookHandle::with_budget(
        vec![path],
        Budget {
            whole_max: 64,
            cache_bytes: 512,
            ..Budget::default()
        },
    )
    .unwrap();
    assert_eq!(book.page_count(), 2);
    assert_eq!(book.page_name(0), Some("2.png"));
    assert_eq!(book.page_name(1), Some("10.png"));
    let mut v = ViewState::new(0, 30, 15);
    v.fit = Fit::Contain;
    let first = book.render(v).unwrap();
    assert_eq!(first.source_size, (120, 60));
    assert_eq!((first.base.width, first.base.height), (30, 15));
    v.zoom = 2.;
    assert_eq!(book.render(v).unwrap().base.width, 60);
    v.zoom = 4.;
    v.visible = [0.25, 0.5, 0.5, 0.75];
    let high = book.render(v).unwrap();
    assert_eq!(high.base.width, 64);
    let detail = high.detail.unwrap().pixels;
    assert_eq!((detail.width, detail.height), (30, 15));
    assert_eq!(&detail.rgba[..4], &[30, 30, 1, 255]);
    v.visible = [0., 0., 0.25, 0.25];
    let pan = book.render(v).unwrap();
    assert!(std::sync::Arc::ptr_eq(&high.base, &pan.base));
    assert_eq!(pan.timings.read_us, 0);
    assert_eq!(pan.timings.decode_us, 0);
    assert_eq!(&pan.detail.unwrap().pixels.rgba[..4], &[0, 0, 1, 255]);
    v.page = 1;
    assert_eq!(book.render(v).unwrap().base.rgba[2], 2);
    v.page = 0;
    assert!(book.render(v).unwrap().timings.decode_us > 0);
}

// Wulfperl avif_native::decode, odd plane strides and fallback paths.
#[test]
fn avif_native_and_scaled() {
    for name in [
        "420-limited-1.avif",
        "422-full-5.avif",
        "444-full-1.avif",
        "alpha.avif",
        "depth10.avif",
    ] {
        let path = fixture(name);
        let expected = wulfperl::decode_rgba(&std::fs::read(&path).unwrap()).unwrap();
        let book = BookHandle::open(path).unwrap();
        let mut v = ViewState::new(0, 8, 10);
        v.fit = Fit::Contain;
        let small = book.render(v).unwrap();
        assert!(small.base.width <= 8 && small.base.height <= 10);
        let full = book.render(ViewState::new(0, 8, 10)).unwrap();
        assert_eq!((full.base.width, full.base.height), full.source_size);
        assert!(full.detail.is_none());
        assert_eq!(full.base.rgba, expected.rgba, "{name}");
    }
}

#[test]
fn viewer_pages_spread_and_rtl() {
    let mut layout = Layout::default();
    assert_eq!(spread(layout, 0, 5, |_| false), [0]);
    assert_eq!(spread(layout, 2, 5, |_| false), [2, 1]);
    layout.cover = false;
    layout.rtl = false;
    assert_eq!(spread(layout, 1, 5, |_| false), [0, 1]);
    assert_eq!(spread(layout, 2, 5, |p| p == 1), [2, 3]);
    layout.spread = false;
    assert_eq!(spread(layout, 3, 5, |_| false), [3]);
    assert_eq!(rotated_size((5, 4), 1), (4, 5));
}

#[test]
fn viewer_column_strip_visible() {
    let c = Column::new(&[(10, 20), (0, 0), (20, 10)], 100., 8.);
    assert_eq!(c.height, 986.);
    assert_eq!(c.visible(200., 8., 0.), 1..1);
    assert_eq!(c.visible(200., 8., 1.), 0..2);
    assert_eq!(c.visible(928., 100., 0.), 2..3);
}

#[test]
fn viewer_loupe_and_visible_part() {
    let (lens, area) = loupe((1200., 800.), (10., 10.), 1., 2.);
    assert_eq!(lens.x, 12.);
    assert_eq!(area.x, 11.);
    let mut v = ViewState::new(0, 800, 600);
    v.fit = Fit::Contain;
    v.zoom = 2.;
    let r = v.placement((1600, 1200), (0., 0.));
    assert_eq!(r.visible_in(v.viewport()), Some([0.25, 0.25, 0.75, 0.75]));
    assert_eq!(r.subrect([0.25, 0.25, 0.75, 0.75]), v.viewport());
    assert_eq!(anti_bleed_pad(800., 101), 4.);
}

#[test]
fn viewer_crisp_zoom_and_bounds() {
    let (_dir, path) = archive();
    let book = BookHandle::open(path).unwrap();
    let mut v = ViewState::new(0, 240, 120);
    v.fit = Fit::Contain;
    v.crisp = true;
    assert_eq!(book.render(v).unwrap().base.width, 240);
    v.zoom = 500.;
    assert_eq!(book.render(v).unwrap().base.width, 120);
    v.visible = [0., 0., 0., 1.];
    assert!(book.request(v).is_err());
    v.visible = [0., 0., 1., 1.];
    v.zoom = f32::NAN;
    assert!(book.request(v).is_err());
}

#[test]
fn directional_prefetch_respects_budget() {
    assert_eq!(scheduler::prefetch(2, 6, true, 10, 25), [3, 4]);
    assert_eq!(scheduler::prefetch(2, 6, false, 10, 30), [1, 0]);
    assert!(scheduler::prefetch(2, 6, false, 10, 9).is_empty());
}

#[test]
fn viewer_update_detail_latest_epoch_wins() {
    let (_dir, path) = archive();
    let book = BookHandle::open(path).unwrap();
    let mut latest = 0;
    for n in 0..80 {
        latest = book.request(ViewState::new(n % 2, 20, 20)).unwrap();
    }
    book.cancel(latest - 1);
    let start = Instant::now();
    loop {
        if let Some(result) = book.try_recv() {
            let frame = result.unwrap();
            assert_eq!((frame.epoch, frame.page), (latest, 1));
            break;
        }
        assert!(start.elapsed() < Duration::from_secs(10));
        std::thread::sleep(Duration::from_millis(2));
    }
    let epoch = book.request(ViewState::new(0, 10, 10)).unwrap();
    book.cancel(epoch);
    assert!(book.try_recv().is_none());
}

#[test]
fn files_preserve_caller_order_and_invalid_input_fails() {
    assert!(BookHandle::open_files(vec![]).is_err());
    let paths = vec![fixture("alpha.avif"), fixture("420-limited-1.avif")];
    let book = BookHandle::open_files(paths).unwrap();
    assert_eq!(book.page_name(0), Some("alpha.avif"));
    assert!(book.render(ViewState::new(2, 10, 10)).is_err());
}

#[test]
fn original_above_8k_preserves_every_pixel_and_reuses_one_allocation() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("wide.png");
    let img = image::RgbaImage::from_fn(8195, 31, |x, y| {
        image::Rgba([x as u8, (x >> 8) as u8, y as u8, (x ^ y) as u8])
    });
    img.save(&path).unwrap();
    let book = BookHandle::with_budget(
        vec![path],
        Budget {
            cache_bytes: 128,
            full_bytes: 256,
            ..Budget::default()
        },
    )
    .unwrap();
    let mut v = ViewState::new(0, 800, 600);
    assert_eq!(v.fit, Fit::Original);
    assert_eq!(v.zoom, 1.);
    let rect = v.placement(img.dimensions(), (0., 0.));
    assert_eq!((rect.width, rect.height), (8195., 31.));
    assert_eq!((rect.x.fract(), rect.y.fract()), (0., 0.));
    v.visible = [0., 0., 0.1, 1.];
    let first = book.render(v).unwrap();
    assert_eq!(first.source_size, img.dimensions());
    assert_eq!((first.base.width, first.base.height), img.dimensions());
    assert!(first.base.rgba == *img.as_raw());
    assert!(first.detail.is_none());
    assert_eq!(first.timings.resize_us, 0);
    v.visible = [0.9, 0., 1., 1.];
    v.width = 600;
    v.height = 800;
    let second = book.render(v).unwrap();
    assert!(std::sync::Arc::ptr_eq(&first.base, &second.base));
    assert_eq!(
        (
            second.timings.decode_us,
            second.timings.read_us,
            second.timings.resize_us
        ),
        (0, 0, 0)
    );
    assert!(second.detail.is_none());
    v.fit = Fit::Contain;
    let fit = book.render(v).unwrap();
    assert_eq!((fit.base.width, fit.base.height), (600, 3));
    v.fit = Fit::Original;
    let restored = book.render(v).unwrap();
    assert!(std::sync::Arc::ptr_eq(&first.base, &restored.base));
}
