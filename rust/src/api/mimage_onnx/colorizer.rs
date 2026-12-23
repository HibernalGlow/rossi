use super::*;
use venire_model_runtime::colorization::{self, SIDE};
pub(super) fn colorize_rgb(
    source: &image::RgbImage,
    model_path: &str,
    chroma_weight: f32,
    model_luminance_weight: f32,
) -> Result<(image::RgbImage, String)> {
    let started = Instant::now();
    let meta = std::fs::metadata(model_path)
        .with_context(|| format!("manga colorizer model missing: {model_path}"))?;
    if meta.len() != 191_335_312 {
        return Err(anyhow!(
            "manga colorizer model size mismatch: {}",
            meta.len()
        ));
    }
    let model_key = format!("{model_path}:{}:{:?}", meta.len(), meta.modified()?);
    ensure_eviction_hook();
    wulfperl::compute_budget::claim_ai_workload(
        wulfperl::compute_budget::AiWorkload::SuperResolution,
    );
    let sessions = SESSIONS.get_or_init(|| Mutex::new(HashMap::new()));
    let mut sessions = sessions
        .lock()
        .map_err(|_| anyhow!("mImage ONNX session cache poisoned"))?;
    sessions.retain(|_, cached| cached.last_used.elapsed() <= SESSION_IDLE_TTL);
    if !sessions.contains_key(&model_key) {
        if wulfperl::compute_budget::is_low_memory_budget() {
            sessions.clear();
        } else {
            sessions.retain(|key, _| !key.starts_with(&format!("{model_path}:")));
        }
        // This generator stalls on the second CoreML call on M4. Keep the
        // Apple SR session policy unchanged and pin this graph to CPU.
        #[cfg(target_os = "windows")]
        let (session, backend) = match build_ort_session(model_path) {
            Ok(session) => (session, ONNX_BACKEND),
            Err(error) => {
                tracing::warn!("colorizer DirectML unavailable: {error}");
                cpu_session(model_path)?
            }
        };
        #[cfg(not(target_os = "windows"))]
        let (session, backend) = cpu_session(model_path)?;
        ensure_session_sweeper();
        sessions.insert(
            model_key.clone(),
            CachedSession {
                backend,
                session,
                model_bytes: meta.len(),
                last_used: Instant::now(),
                is_mangajanai: false,
            },
        );
    }
    let cached = sessions
        .get_mut(&model_key)
        .ok_or_else(|| anyhow!("manga colorizer session cache insert failed"))?;
    cached.last_used = Instant::now();
    let session = &mut cached.session;

    let backend = cached.backend;
    let input_l = colorization::prepare(source);
    let l_tensor = Tensor::from_array(([1usize, 1, SIDE, SIDE], input_l))
        .map_err(|e| anyhow!("colorizer L_bw tensor: {e:?}"))?;
    let sam0 = Tensor::from_array(([1usize, 256, 64, 64], vec![0.0f32; 256 * 64 * 64]))
        .map_err(|e| anyhow!("colorizer sam_level0 tensor: {e:?}"))?;
    let sam1 = Tensor::from_array(([1usize, 256, 32, 32], vec![0.0f32; 256 * 32 * 32]))
        .map_err(|e| anyhow!("colorizer sam_level1 tensor: {e:?}"))?;
    let wd14 = Tensor::from_array(([1usize, 1024], vec![0.0f32; 1024]))
        .map_err(|e| anyhow!("colorizer wd14_embedding tensor: {e:?}"))?;
    let outputs = session
        .run(ort::inputs![
            "L_bw" => l_tensor,
            "sam_level0" => sam0,
            "sam_level1" => sam1,
            "wd14_embedding" => wd14,
        ])
        .map_err(|e| anyhow!("manga colorizer inference: {e:?}"))?;
    let (shape, predicted) = outputs
        .get("rgb_pred")
        .context("missing rgb_pred")?
        .try_extract_tensor::<f32>()
        .map_err(|e| anyhow!("manga colorizer output: {e:?}"))?;
    if shape.len() != 4
        || shape[0] != 1
        || shape[1] != 3
        || shape[2] != SIDE as i64
        || shape[3] != SIDE as i64
    {
        return Err(anyhow!(
            "unexpected manga colorizer output shape: {shape:?}"
        ));
    }
    let mut result =
        colorization::decode(predicted, source.dimensions()).context("invalid rgb_pred")?;
    drop(outputs);
    drop(sessions);
    let infer_ms = started.elapsed().as_millis();
    let fuse = |out: &mut [u8], src: &[u8]| {
        for (model, original) in out.chunks_exact_mut(3).zip(src.chunks_exact(3)) {
            let rgb = colorization::fuse_lab_color(
                original.try_into().unwrap(),
                model[..].try_into().unwrap(),
                chroma_weight,
                model_luminance_weight,
            );
            model.copy_from_slice(&rgb.0);
        }
    };
    if let Some(pool) = ai_cpu_pool() {
        use rayon::prelude::*;
        pool.install(|| {
            result
                .par_chunks_mut(3 * 8192)
                .zip(source.as_raw().par_chunks(3 * 8192))
                .for_each(|(dst, src)| fuse(dst, src))
        });
    } else {
        fuse(result.as_mut(), source.as_raw());
    }
    Ok((
        result,
        format!("model=manga_light_colorizer_v6 backend={backend} infer_ms={infer_ms}"),
    ))
}

// A saturated two-tone cover can also lie on a single principal axis.
pub(super) fn is_monochrome(rgb: &image::RgbImage) -> bool {
    if !is_near_monochrome_rgb(rgb, 12) {
        return false;
    }
    let stride = (rgb.as_raw().len() / 3).div_ceil(MONO_SAMPLE_LIMIT).max(1);
    let mut total = 0;
    let mut colorful = 0;
    for px in rgb.pixels().step_by(stride) {
        let [r, g, b] = px.0;
        total += 1;
        if r.max(g).max(b) - r.min(g).min(b) > 40 {
            colorful += 1;
        }
    }
    colorful * 20 <= total
}

fn cpu_session(model_path: &str) -> Result<(Session, &'static str)> {
    let session = Session::builder()?
        .with_intra_threads(ai_cpu_threads(
            std::thread::available_parallelism().map_or(1, |n| n.get()),
        ))
        .map_err(|e| anyhow!("threads: {e:?}"))?
        .with_execution_providers([ep::CPU::default().build()])
        .map_err(|e| anyhow!("CPU: {e:?}"))?
        .commit_from_file(model_path)?;
    Ok((session, "ONNXRuntime(CPU)"))
}
