use std::path::PathBuf;
use std::sync::mpsc;

use image::{ImageBuffer, Rgb};
use wulfperl::ai_tiles::compute_tiles;

fn test_model_path(name: &str) -> PathBuf {
    let root = std::env::var_os("WULFPERL_MODEL_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| {
            panic!(
                "WULFPERL_MODEL_DIR must point to downloaded model fixtures when running ignored ONNX tests"
            )
        });
    let path = root.join(name);
    assert!(
        path.is_file(),
        "model fixture is missing: {}",
        path.display()
    );
    path
}

use super::{
    RawBufferPool, TILE_OVERLAP, TileWork, blend_tile_into_rgb, decode_input,
    is_near_monochrome_rgb, model_kind_file, model_output_scale, select_mangajanai_model_id,
};

#[test]
#[ignore = "requires MANGA_COLORIZER_MODEL_PATH"]
fn probe_manga_colorizer_model_metadata() {
    let path = PathBuf::from(std::env::var_os("MANGA_COLORIZER_MODEL_PATH").unwrap());
    let mut session = ort::session::Session::builder()
        .unwrap()
        .commit_from_file(path)
        .unwrap();
    for input in session.inputs() {
        println!("INPUT name={} dtype={:?}", input.name(), input.dtype());
    }
    for output in session.outputs() {
        println!("OUTPUT name={} dtype={:?}", output.name(), output.dtype());
    }
    let l =
        ort::value::Tensor::from_array(([1usize, 1, 512, 512], vec![0.5f32; 512 * 512])).unwrap();
    let sam0 = ort::value::Tensor::from_array(([1usize, 256, 64, 64], vec![0.0f32; 256 * 64 * 64]))
        .unwrap();
    let sam1 = ort::value::Tensor::from_array(([1usize, 256, 32, 32], vec![0.0f32; 256 * 32 * 32]))
        .unwrap();
    let tags = ort::value::Tensor::from_array(([1usize, 1024], vec![0.0f32; 1024])).unwrap();
    let outputs = session
        .run(ort::inputs![
            "L_bw" => l,
            "sam_level0" => sam0,
            "sam_level1" => sam1,
            "wd14_embedding" => tags,
        ])
        .unwrap();
    let output = outputs["rgb_pred"].try_extract_tensor::<f32>().unwrap();
    let (shape, data) = output;
    let min = data.iter().copied().fold(f32::INFINITY, f32::min);
    let max = data.iter().copied().fold(f32::NEG_INFINITY, f32::max);
    println!("OUTPUT shape={shape:?} min={min} max={max}");
}

#[test]
fn decodes_by_content_when_the_path_has_no_extension() {
    let dir = std::env::temp_dir().join(format!(
        "rossi_decode_input_{}_{}",
        std::process::id(),
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos()
    ));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("f_10648151397049399612908539236423182778");
    image::RgbImage::from_pixel(8, 6, image::Rgb([200, 30, 30]))
        .save_with_format(&path, image::ImageFormat::Jpeg)
        .unwrap();
    let decoded = decode_input(path.to_str().unwrap()).unwrap();
    assert_eq!((decoded.width(), decoded.height()), (8, 6));
    std::fs::remove_dir_all(&dir).ok();
}

#[test]
fn rejects_non_image_content_with_the_path_in_the_error() {
    let dir = std::env::temp_dir().join(format!("rossi_decode_bad_{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("not_an_image");
    std::fs::write(&path, b"hello").unwrap();
    let err = decode_input(path.to_str().unwrap()).unwrap_err();
    assert!(format!("{err:#}").contains("decode input:"));
    std::fs::remove_dir_all(&dir).ok();
}

#[test]
fn denoise_uses_its_fixed_one_x_model() {
    assert_eq!(
        model_kind_file("denoise_realplksr").unwrap(),
        "dejpg_realplksr_otf.onnx"
    );
    assert_eq!(model_output_scale("denoise_realplksr"), 1);
}

#[test]
fn upscalers_remain_four_x_and_mangajanai_matches_scale() {
    for id in [
        "realcugan_4x",
        "realesrgan_anime6b",
        "realesrgan_x4plus",
        "realesr_general_v3",
        "nmkd_siax_4x",
        "mangajanai_4x_1200p",
        "mangajanai_4x_2048p",
    ] {
        assert!(model_kind_file(id).is_ok());
        assert_eq!(model_output_scale(id), 4);
    }
    for id in ["mangajanai_2x_1200p", "mangajanai_2x_2048p"] {
        assert!(model_kind_file(id).is_ok());
        assert_eq!(model_output_scale(id), 2);
    }
}

#[test]
fn parallel_row_band_blend_matches_serial_exactly() {
    let pool = rayon::ThreadPoolBuilder::new()
        .num_threads(3)
        .build()
        .unwrap();
    let (iw, ih, tile, scale) = (260u32, 240u32, 192u32, 4u32);
    let out_w = iw * scale;
    let out_h = ih * scale;
    let tiles = compute_tiles(iw, ih, tile, TILE_OVERLAP);
    assert!(tiles.len() >= 4);

    let mut serial_out = ImageBuffer::<Rgb<u8>, Vec<u8>>::new(out_w, out_h);
    let mut parallel_out = ImageBuffer::<Rgb<u8>, Vec<u8>>::new(out_w, out_h);
    let sw = (tile * scale) as usize;
    let sh = sw;
    let plane = sw * sh;

    for (idx, rect) in tiles.into_iter().enumerate() {
        let raw_buf: Vec<f32> = (0..3 * plane)
            .map(|i| (((i * 17 + idx * 53) % 256) as f32) / 255.0)
            .collect();
        let work = TileWork {
            tile_rect: rect,
            raw_buf,
            sw,
            sh,
            scale,
        };
        blend_tile_into_rgb(None, &mut serial_out, out_w, &work).unwrap();
        blend_tile_into_rgb(Some(&pool), &mut parallel_out, out_w, &work).unwrap();
    }
    assert_eq!(serial_out.as_raw(), parallel_out.as_raw());
}

#[test]
fn raw_buffer_pool_caps_at_four_and_reuses_buffers() {
    let (tx, rx) = mpsc::sync_channel::<Vec<f32>>(4);
    let mut pool = RawBufferPool::new(rx, 4);
    let mut held = Vec::new();
    for i in 0..4 {
        let mut b = pool.acquire(128);
        b.push(i as f32);
        held.push(b);
    }
    assert_eq!(pool.minted, 4);
    for b in held {
        tx.try_send(b).unwrap();
    }
    for _ in 0..10 {
        let b = pool.acquire(128);
        assert_eq!(pool.minted, 4);
        tx.try_send(b).unwrap();
    }
}

#[test]
fn near_monochrome_detection_distinguishes_tinted_bw_from_color() {
    let tinted_bw = image::RgbImage::from_fn(64, 64, |x, _| {
        let v = (x * 4).min(240) as u8;
        // Warm yellowed manga paper tint along one axis
        image::Rgb([v, (v as f32 * 0.96) as u8, (v as f32 * 0.88) as u8])
    });
    assert!(is_near_monochrome_rgb(&tinted_bw, 12));

    let colored = image::RgbImage::from_fn(64, 64, |x, y| {
        if x < 32 {
            image::Rgb([220, 30, 30])
        } else if y < 32 {
            image::Rgb([30, 210, 40])
        } else {
            image::Rgb([40, 60, 230])
        }
    });
    assert!(!is_near_monochrome_rgb(&colored, 12));
}

#[test]
fn mangajanai_model_selection_follows_height_and_scale() {
    assert_eq!(
        select_mangajanai_model_id(900, "auto"),
        "mangajanai_4x_1200p"
    );
    assert_eq!(
        select_mangajanai_model_id(1520, "auto"),
        "mangajanai_2x_1500p"
    );
    assert_eq!(
        select_mangajanai_model_id(1520, "4x"),
        "mangajanai_4x_1500p"
    );
    assert_eq!(
        select_mangajanai_model_id(1980, "2x"),
        "mangajanai_2x_1920p"
    );
}

#[test]
fn mangajanai_tile_size_is_fixed_for_halftone_quality_and_other_models_unchanged() {
    for id in [
        "mangajanai_2x_1200p",
        "mangajanai_2x_1300p",
        "mangajanai_2x_1400p",
        "mangajanai_2x_1500p",
        "mangajanai_2x_1600p",
        "mangajanai_2x_1920p",
        "mangajanai_2x_2048p",
    ] {
        assert_eq!(super::resolve_tile_size(id, None, 0), 512);
        assert_eq!(super::resolve_tile_size(id, None, 192), 512);
    }
    for id in [
        "mangajanai_4x_1200p",
        "mangajanai_4x_1300p",
        "mangajanai_4x_1400p",
        "mangajanai_4x_1500p",
        "mangajanai_4x_1600p",
        "mangajanai_4x_1920p",
        "mangajanai_4x_2048p",
    ] {
        assert_eq!(super::resolve_tile_size(id, None, 0), 256);
        assert_eq!(super::resolve_tile_size(id, None, 192), 256);
    }
    assert_eq!(super::resolve_tile_size("realesr_general_v3", None, 0), 512);
    assert_eq!(super::resolve_tile_size("denoise_realplksr", None, 0), 256);
    assert_eq!(super::resolve_tile_size("realcugan_4x", None, 0), 192);
    assert_eq!(super::resolve_tile_size("realcugan_4x", None, 320), 320);
    assert_eq!(
        super::resolve_tile_size("mangajanai_2x_1200p", Some(384), 0),
        384
    );
}

#[test]
fn mangajanai_session_lru_caps_at_two_without_evicting_ordinary_sessions() {
    let t0 = std::time::Instant::now();
    let t1 = t0 + std::time::Duration::from_secs(1);
    let t2 = t0 + std::time::Duration::from_secs(2);
    let mut entries = std::collections::HashMap::new();
    entries.insert("ordinary".to_string(), (false, t0));
    entries.insert("manga_old".to_string(), (true, t1));
    entries.insert("manga_new".to_string(), (true, t2));

    // 插入第 3 个 MangaJaNai 模型时，只驱逐最旧的 MangaJaNai 会话，不碰普通模型。
    let evict =
        super::mangajanai_eviction_keys(&entries, true, super::MANGAJANAI_SESSION_LIMIT, |v| *v);
    assert_eq!(evict, vec!["manga_old".to_string()]);

    // 插入普通模型时，不驱逐任何 MangaJaNai 会话。
    let evict_ordinary =
        super::mangajanai_eviction_keys(&entries, false, super::MANGAJANAI_SESSION_LIMIT, |v| *v);
    assert!(evict_ordinary.is_empty());
}

#[tokio::test]
#[ignore = "runs a 28 MB ONNX model; use for local backend verification"]
async fn realplksr_preserves_image_size() {
    let model = test_model_path("dejpg_realplksr_otf.onnx");
    let dir = tempfile::tempdir().unwrap();
    let input = dir.path().join("input.png");
    let output = dir.path().join("output.png");
    image::RgbImage::from_pixel(16, 16, image::Rgb([80, 110, 140]))
        .save(&input)
        .unwrap();
    super::mimage_onnx_upscale(
        input.display().to_string(),
        output.display().to_string(),
        model.display().to_string(),
        "denoise_realplksr".to_string(),
        0,
    )
    .await
    .unwrap();
    assert_eq!(image::image_dimensions(output).unwrap(), (16, 16));
}

#[test]
#[ignore = "benchmarks single-page ONNX upscale timing"]
fn onnx_pipeline_bench() {
    let dir = tempfile::tempdir().unwrap();
    let model_src = test_model_path("realcugan_4x_conservative.onnx");
    let model_dst = dir.path().join("realcugan_4x_conservative.onnx");
    std::fs::copy(&model_src, &model_dst).unwrap();

    let img = image::RgbImage::from_fn(1024, 1536, |x, y| {
        image::Rgb([
            ((x * 3 + y) % 256) as u8,
            ((x + y * 5) % 256) as u8,
            ((x ^ y) % 256) as u8,
        ])
    });
    let model_path = model_dst.to_str().unwrap();
    let (_, warm) = super::run_model_on_rgb(&img, model_path, "realcugan_4x", 0).unwrap();
    eprintln!("WARMUP: {warm}");
    let (_, run1) = super::run_model_on_rgb(&img, model_path, "realcugan_4x", 0).unwrap();
    eprintln!("CACHED: {run1}");
}

#[tokio::test]
async fn colorizer_skips_color_and_protects_source() {
    let folder = tempfile::tempdir().unwrap();
    let src = folder.path().join("sample.png").display().to_string();
    let out = folder.path().join("out.png").display().to_string();
    let rgb = image::RgbImage::from_fn(64, 64, |x, y| {
        if (x + y) % 2 == 0 {
            Rgb([255, 0, 0])
        } else {
            Rgb([0, 0, 255])
        }
    });
    rgb.save(&src).unwrap();
    let run = |path: String, mono| {
        super::manga_colorize_file(src.clone(), path, "missing".into(), 1., 0., mono)
    };
    assert!(run(src.clone(), true).await.is_err());
    assert!(run(out.clone(), true).await.unwrap().is_none());
    assert!(run(out.clone(), false).await.is_err());
    assert!(!std::path::Path::new(&out).exists());
    assert_eq!(image::open(&src).unwrap().to_rgb8(), rgb);
}

#[tokio::test]
#[ignore = "requires MANGA_COLORIZER_MODEL_PATH and MANGA_COLORIZER_SAMPLES with box_0003.png through box_0005.png"]
async fn colorize_sample_pages() {
    let model = std::env::var("MANGA_COLORIZER_MODEL_PATH").unwrap();
    let dir = PathBuf::from(std::env::var_os("MANGA_COLORIZER_SAMPLES").unwrap());
    let output = tempfile::Builder::new()
        .prefix("mlc-result")
        .tempdir_in(&dir)
        .unwrap()
        .keep();
    println!("results: {}", output.display());
    for page in 3..=5 {
        let name = format!("box_{page:04}.png");
        let input = dir.join(&name);
        let target = output.join(&name);
        let result = super::manga_colorize_file(
            input.display().to_string(),
            target.display().to_string(),
            model.clone(),
            1.,
            0.,
            true,
        )
        .await
        .unwrap()
        .unwrap();
        println!("{page}: {result}");
        assert_eq!(
            image::image_dimensions(&input).unwrap(),
            image::image_dimensions(&target).unwrap()
        );
    }
}
