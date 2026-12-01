use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;

use criterion::{Criterion, black_box, criterion_group, criterion_main};
use perf_rust_bench::{
    rust_json_scan_items, rust_map_lookup, rust_rgba_luma_sum, rust_sort_filter, rust_vector_sum,
};

fn bench_core(c: &mut Criterion) {
    let fixtures = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../fixtures");
    let json100kb = fs::read(fixtures.join("json/payload_100kb.json")).expect("payload_100kb.json");
    let rgba512 = fs::read(fixtures.join("images/rgba_512x512.bin")).expect("rgba_512x512.bin");
    let ints_raw =
        fs::read_to_string(fixtures.join("collections/ints_100k.json")).expect("ints_100k.json");
    let ints100k: Vec<i32> = ints_raw
        .trim()
        .trim_start_matches('[')
        .trim_end_matches(']')
        .split(',')
        .filter_map(|s| s.trim().parse::<i32>().ok())
        .collect();
    let ints10k = &ints100k[..10_000.min(ints100k.len())];
    let mut map = HashMap::with_capacity(ints100k.len());
    for (i, &v) in ints100k.iter().enumerate() {
        map.insert(v, i as i32);
    }

    c.bench_function("rust_criterion/json_scan_100kb", |b| {
        b.iter(|| rust_json_scan_items(black_box(&json100kb)))
    });
    c.bench_function("rust_criterion/sort_filter_10k", |b| {
        b.iter(|| rust_sort_filter(black_box(ints10k)))
    });
    c.bench_function("rust_criterion/map_lookup_10k", |b| {
        b.iter(|| rust_map_lookup(black_box(&map), black_box(ints10k)))
    });
    c.bench_function("rust_criterion/rgba_luma_512x512", |b| {
        b.iter(|| rust_rgba_luma_sum(black_box(&rgba512)))
    });
    c.bench_function("rust_criterion/vector_sum_100k", |b| {
        b.iter(|| rust_vector_sum(black_box(&ints100k)))
    });
}

criterion_group!(benches, bench_core);
criterion_main!(benches);
