use rossi_reader_engine::{
    BookHandle, Budget, ViewState,
    sorting::{PageOrder, SortMode},
};
use std::time::{Duration, Instant};

#[test]
fn natural_order_and_manual_move_preserve_source() {
    let names = ["Page１０.png", "2.png", "#2.png", "page2.png", "page01.png"];
    let order = PageOrder::new(&names, SortMode::Natural);
    assert_eq!(order.indices(), [1, 2, 4, 3, 0]);
    let moved = order.moved(0, 4).unwrap();
    assert_eq!(moved.indices(), [2, 4, 3, 1, 0]);
    let id = order.source_index(0).unwrap();
    assert_eq!(moved.position_of(id), Some(3));
    assert_eq!(moved.moved(3, 0).unwrap(), order);
    assert!(moved.moved(5, 0).is_none());
    assert_eq!(order.position_of(6), None);
    assert_eq!(order.source_index(5), None);
    for bad in [vec![1, 2], vec![1, 2, 3, 4, 5], vec![0, 1, 2, 3, 3]] {
        assert_eq!(
            PageOrder::new(&names, SortMode::Custom(bad)),
            PageOrder::source(5)
        );
    }
}

fn fixture(cache_bytes: usize) -> (tempfile::TempDir, BookHandle) {
    let dir = tempfile::tempdir().unwrap();
    let paths = [10u8, 2, 1].map(|n| {
        let path = dir.path().join(format!("page{n}.png"));
        image::RgbaImage::from_pixel(40, 32, image::Rgba([n, 0, 0, 255]))
            .save(&path)
            .unwrap();
        path
    });
    let book = BookHandle::with_budget(
        paths.to_vec(),
        Budget {
            cache_bytes,
            ..Budget::default()
        },
    )
    .unwrap();
    (dir, book)
}
fn wait_until(mut f: impl FnMut() -> bool) {
    let start = Instant::now();
    while !f() {
        assert!(start.elapsed() < Duration::from_secs(4));
        std::thread::sleep(Duration::from_millis(2))
    }
}

#[test]
fn displayed_neighbor_warms_only_encoded_bytes_and_cancel_releases() {
    let (_dir, book) = fixture(1024);
    let order = book.page_order(SortMode::Custom(vec![1, 0, 2]));
    let first = book
        .render_ordered(ViewState::new(0, 30, 20), &order)
        .unwrap();
    assert_eq!((first.page, first.base.rgba[0]), (1, 2));
    let weak = std::sync::Arc::downgrade(&first.base);
    drop(first);
    wait_until(|| book.cache_stats().prefetched_page == Some(0));
    let stats = book.cache_stats();
    assert_eq!(stats.full_page, Some(1));
    assert_eq!(stats.full_bytes, 40 * 32 * 4);
    assert_eq!(stats.scaled_bytes, 0);
    assert!((1..=1024).contains(&stats.encoded_bytes));
    let second = book
        .render_ordered(ViewState::new(1, 20, 30), &order)
        .unwrap();
    assert_eq!((second.page, second.base.rgba[0]), (0, 10));
    assert_eq!(second.timings.read_us, 0);
    assert_eq!(book.cache_stats().prefetch_hits, 1);
    assert!(weak.upgrade().is_none());
    wait_until(|| book.cache_stats().prefetched_page == Some(2));
    let back = book
        .render_ordered(ViewState::new(0, 30, 20), &order)
        .unwrap();
    assert_eq!(back.page, 1);
    assert_eq!(book.cache_stats().encoded_bytes, 0);
    book.cancel(back.epoch);
    let stats = book.cache_stats();
    assert_eq!(
        (stats.full_bytes, stats.encoded_bytes, stats.scaled_bytes),
        (0, 0, 0)
    );
    assert!(
        book.render_ordered(ViewState::new(0, 30, 20), &PageOrder::source(2))
            .is_err()
    );
}

#[test]
fn async_trim_and_oversize_budget_do_not_retain_pixels() {
    let (_dir, book) = fixture(1024);
    book.request(ViewState::new(0, 30, 20)).unwrap();
    wait_until(|| book.cache_stats().prefetched_page == Some(1));
    book.trim_memory();
    assert!(book.try_recv().is_none());
    assert_eq!(book.cache_stats(), Default::default());
    let (_dir, book) = fixture(1);
    let frame = book.render(ViewState::new(0, 30, 20)).unwrap();
    assert_eq!(frame.base.width, 40);
    let next = book.render(ViewState::new(1, 30, 20)).unwrap();
    assert_eq!(book.cache_stats().prefetch_hits, 0);
    book.cancel(next.epoch);
    assert_eq!(book.cache_stats(), Default::default());
}

#[test]
fn presentation_owned_pixels_only_stage_the_selected_neighbor() {
    let (_dir, book) = fixture(1024);
    let view = |page| ViewState::new(page, 20, 16);
    book.render_base(view(0), 1024).unwrap();
    assert_eq!(book.cache_stats(), Default::default());
    let len = book
        .preload_encoded(2, |bytes| (bytes.len(), false))
        .unwrap()
        .unwrap();
    let stats = book.cache_stats();
    assert_eq!(stats.prefetched_page, Some(2));
    assert!((len..=1024).contains(&stats.encoded_bytes));
    let (second, t) = book.render_base(view(2), 1024).unwrap();
    let rossi_reader_engine::BasePixels::Rgba(second) = second else {
        panic!("PNG")
    };
    assert_eq!((second.rgba[0], t.read_us), (1, 0));
    let stats = book.cache_stats();
    assert_eq!(stats.prefetch_hits, 1);
    assert_eq!(
        (stats.full_bytes, stats.scaled_bytes, stats.encoded_bytes),
        (0, 0, 0)
    );
    assert!(book.preload_encoded(0, |_| ((), false)).unwrap().is_some());
    book.trim_memory();
    assert_eq!(book.cache_stats().encoded_bytes, 0);
    assert!(book.preload_encoded(1, |_| ((), false)).unwrap().is_none());
    let (_dir, tiny) = fixture(1);
    tiny.render_base(view(0), 1024).unwrap();
    assert!(tiny.preload_encoded(2, |_| ((), false)).unwrap().is_none());
    assert_eq!(tiny.cache_stats(), Default::default());
}

#[test]
fn native_planes_are_single_use_and_obey_trim_and_byte_limits() {
    let image = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../wulfperl/tests/data/avif/444-full-1.avif");
    let render = |book: &BookHandle, page| {
        book.render_base(ViewState::new(page, 32, 48), 1024)
            .unwrap()
            .0
    };
    for full_bytes in [0, 2, 1 << 20] {
        let book = BookHandle::with_budget(
            vec![image.clone(), image.clone()],
            Budget {
                full_bytes,
                ..Budget::default()
            },
        )
        .unwrap();
        render(&book, 0);
        let warm = || book.preload_encoded(1, |_| ((), true)).unwrap().unwrap();
        warm();
        let stats = book.cache_stats();
        assert_eq!(stats.plane_bytes > 0, full_bytes == 1 << 20);
        assert!(stats.plane_bytes <= full_bytes);
        assert_eq!(stats.full_bytes, 0);
        let rossi_reader_engine::BasePixels::BgraTiles { tiles, .. } = render(&book, 1) else {
            panic!("AVIF tiles")
        };
        let stats = book.cache_stats();
        assert_eq!(
            (stats.prefetch_hits, stats.plane_bytes, stats.encoded_bytes),
            (1, 0, 0)
        );
        let rossi_reader_engine::BasePixels::BgraTiles { tiles: cold, .. } = render(&book, 0)
        else {
            panic!("AVIF tiles")
        };
        assert_eq!(cold, tiles);
        warm();
        book.trim_memory();
        let stats = book.cache_stats();
        assert_eq!((stats.plane_bytes, stats.encoded_bytes), (0, 0));
    }
}
