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
