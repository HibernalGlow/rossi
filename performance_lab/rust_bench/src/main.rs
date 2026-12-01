use std::collections::HashMap;
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::Instant;

use perf_rust_bench::{
    create_synthetic_cbz, rust_cbz_offset_direct_read, rust_cbz_reopen_parse_cd_read,
    rust_json_scan_items, rust_map_lookup, rust_rgba_luma_sum, rust_sort_filter,
    rust_tile_merge_parallel, rust_tile_merge_scalar, rust_vector_sum,
};

struct BenchResult {
    name: &'static str,
    module: &'static str,
    iterations: usize,
    mean_us: f64,
    p50_us: f64,
    p95_us: f64,
    p99_us: f64,
    min_us: f64,
    max_us: f64,
    stddev_us: f64,
    sink: u64,
}

fn measure<F>(
    name: &'static str,
    module: &'static str,
    warmup: usize,
    iterations: usize,
    mut f: F,
) -> BenchResult
where
    F: FnMut() -> u64,
{
    let mut sink = 0u64;
    for _ in 0..warmup {
        sink = sink.wrapping_add(f());
    }
    let mut samples = Vec::with_capacity(iterations);
    for _ in 0..iterations {
        let t0 = Instant::now();
        sink = sink.wrapping_add(f());
        samples.push(t0.elapsed().as_secs_f64() * 1_000_000.0);
    }
    samples.sort_by(|a, b| a.total_cmp(b));
    let mean = samples.iter().sum::<f64>() / samples.len() as f64;
    let var = samples
        .iter()
        .map(|v| (v - mean) * (v - mean))
        .sum::<f64>()
        / samples.len() as f64;

    let pct = |p: f64| -> f64 {
        let idx = ((samples.len() - 1) as f64 * p).round() as usize;
        samples[idx.min(samples.len() - 1)]
    };

    BenchResult {
        name,
        module,
        iterations,
        mean_us: round2(mean),
        p50_us: round2(pct(0.50)),
        p95_us: round2(pct(0.95)),
        p99_us: round2(pct(0.99)),
        min_us: round2(samples[0]),
        max_us: round2(samples[samples.len() - 1]),
        stddev_us: round2(var.sqrt()),
        sink,
    }
}

fn round2(v: f64) -> f64 {
    (v * 100.0).round() / 100.0
}

fn parse_int_array(raw: &str) -> Vec<i32> {
    raw.trim()
        .trim_start_matches('[')
        .trim_end_matches(']')
        .split(',')
        .filter_map(|s| s.trim().parse::<i32>().ok())
        .collect()
}

fn arg_value(args: &[String], flag: &str) -> Option<String> {
    for i in 0..args.len().saturating_sub(1) {
        if args[i] == flag {
            return Some(args[i + 1].clone());
        }
    }
    None
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let lab_root = arg_value(&args, "--lab-root")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("performance_lab"));
    let out_path = arg_value(&args, "--output")
        .map(PathBuf::from)
        .unwrap_or_else(|| lab_root.join("reports/raw/rust_bench.json"));
    let platform = arg_value(&args, "--platform").unwrap_or_else(|| env::consts::OS.to_string());

    let fixtures = lab_root.join("fixtures");
    let json1kb = fs::read(fixtures.join("json/payload_1kb.json")).expect("payload_1kb.json");
    let json100kb =
        fs::read(fixtures.join("json/payload_100kb.json")).expect("payload_100kb.json");
    let json2mb = fs::read(fixtures.join("json/payload_2mb.json")).expect("payload_2mb.json");
    let ints100k = parse_int_array(
        &fs::read_to_string(fixtures.join("collections/ints_100k.json")).expect("ints_100k.json"),
    );
    let ints10k = &ints100k[..10_000.min(ints100k.len())];
    let rgba512 = fs::read(fixtures.join("images/rgba_512x512.bin")).expect("rgba_512x512.bin");

    let mut lookup_map = HashMap::with_capacity(ints100k.len());
    for (i, &v) in ints100k.iter().enumerate() {
        lookup_map.insert(v, i as i32);
    }

    // 构造 Rossi 500 页合成 CBZ（每页 32 KB，共 ~16 MB）与 4x 超分 tile 融合缓冲（768x768）
    let cbz_path = env::temp_dir().join("rossi_perf_lab_500p.cbz");
    let cbz_offsets = create_synthetic_cbz(&cbz_path, 500, 32 * 1024);
    let mut cbz_cursor = 0usize;

    let tile_w = 768usize;
    let tile_h = 768usize;
    let raw_tile: Vec<f32> = (0..(3 * tile_w * tile_h))
        .map(|i| ((i % 256) as f32) / 255.0)
        .collect();
    let mut out_scalar = vec![0u8; tile_w * tile_h * 3];
    let mut w_scalar = vec![0.0f32; tile_w * tile_h];
    let mut out_parallel = vec![0u8; tile_w * tile_h * 3];
    let mut w_parallel = vec![0.0f32; tile_w * tile_h];

    let results = vec![
        measure("rust.json_scan_1kb", "rust", 50, 400, || {
            rust_json_scan_items(&json1kb) as u64
        }),
        measure("rust.json_scan_100kb", "rust", 10, 100, || {
            rust_json_scan_items(&json100kb) as u64
        }),
        measure("rust.json_scan_2mb", "rust", 3, 25, || {
            rust_json_scan_items(&json2mb) as u64
        }),
        measure("rust.list_sort_filter_10k", "rust", 10, 80, || {
            rust_sort_filter(ints10k) as u64
        }),
        measure("rust.list_sort_filter_100k", "rust", 5, 30, || {
            rust_sort_filter(&ints100k) as u64
        }),
        measure("rust.map_lookup_10k_in_100k", "rust", 10, 100, || {
            rust_map_lookup(&lookup_map, ints10k) as u64
        }),
        measure("rust.image_rgba_luma_512x512", "rust", 10, 100, || {
            rust_rgba_luma_sum(&rgba512)
        }),
        measure("rust.vector_sum_100k", "rust", 20, 200, || {
            rust_vector_sum(&ints100k) as u64
        }),
        measure("rossi.cbz_500p_reopen_parse_cd", "rossi_reader", 10, 100, || {
            cbz_cursor = (cbz_cursor + 37) % cbz_offsets.len();
            rust_cbz_reopen_parse_cd_read(&cbz_path, cbz_cursor)
        }),
        measure("rossi.cbz_500p_offset_direct", "rossi_reader", 10, 100, || {
            cbz_cursor = (cbz_cursor + 37) % cbz_offsets.len();
            let (start, size) = cbz_offsets[cbz_cursor];
            rust_cbz_offset_direct_read(&cbz_path, start, size)
        }),
        measure("rossi.sr_tile_merge_768_scalar", "rossi_reader", 3, 20, || {
            w_scalar.fill(0.0);
            rust_tile_merge_scalar(&mut out_scalar, &mut w_scalar, &raw_tile, tile_w, tile_h)
        }),
        measure("rossi.sr_tile_merge_768_parallel_4t", "rossi_reader", 3, 20, || {
            w_parallel.fill(0.0);
            rust_tile_merge_parallel(&mut out_parallel, &mut w_parallel, &raw_tile, tile_w, tile_h)
        }),
    ];
    let _ = fs::remove_file(&cbz_path);

    let mut json = String::from("{\n");
    json.push_str("  \"suite\": \"rust_bench\",\n");
    json.push_str(&format!("  \"platform\": \"{}\",\n", platform));
    json.push_str("  \"benchmarks\": [\n");
    for (i, r) in results.iter().enumerate() {
        let comma = if i + 1 < results.len() { "," } else { "" };
        json.push_str(&format!(
            "    {{\"name\": \"{}\", \"module\": \"{}\", \"unit\": \"us\", \"iterations\": {}, \"mean_us\": {:.2}, \"p50_us\": {:.2}, \"p95_us\": {:.2}, \"p99_us\": {:.2}, \"min_us\": {:.2}, \"max_us\": {:.2}, \"stddev_us\": {:.2}, \"sink\": {}}}{}\n",
            r.name, r.module, r.iterations, r.mean_us, r.p50_us, r.p95_us, r.p99_us, r.min_us, r.max_us, r.stddev_us, r.sink & 0xFFFF, comma
        ));
    }
    json.push_str("  ]\n}\n");

    if let Some(parent) = Path::new(&out_path).parent() {
        fs::create_dir_all(parent).expect("create reports dir");
    }
    fs::write(&out_path, json).expect("write rust_bench.json");
    println!(
        "rust_bench completed: {} cases -> {}",
        results.len(),
        out_path.display()
    );
}
