use super::*;
use wulfperl::decode::PagePixels;

fn pair() -> (WgpuResampler, WgpuResampler) {
    let (device, queue) = super::tests::init_test_device().expect("GPU tests require an adapter");
    (
        WgpuResampler::new(device.clone(), queue.clone()).unwrap(),
        WgpuResampler::new(device, queue).unwrap(),
    )
}

fn page(width: u32, height: u32, seed: u8) -> Arc<PagePixels> {
    Arc::new(PagePixels {
        width,
        height,
        source_width: width,
        source_height: height,
        rgba: (0..height)
            .flat_map(|y| {
                (0..width).flat_map(move |x| {
                    [
                        (x * 17 + y * 3) as u8 ^ seed,
                        (x / 3 + y * 31) as u8 ^ seed,
                        (x / 2 + y / 2) as u8 ^ seed,
                        (x + y) as u8 ^ seed,
                    ]
                })
            })
            .collect(),
    })
}

fn render(
    resampler: &mut WgpuResampler,
    pixels: &Arc<PagePixels>,
    width: u32,
    height: u32,
    tracked: bool,
    anime: bool,
) -> (Vec<u8>, ResampleTimings) {
    let stride = width as usize * 4 + 20;
    let mut output = vec![0xa5; stride * height as usize];
    let timings = if tracked {
        resampler.resample_page_to_buffer_timed(
            pixels,
            width,
            height,
            output.as_mut_ptr(),
            stride,
            anime,
        )
    } else {
        resampler.resample_to_buffer_timed(
            &pixels.rgba,
            pixels.width,
            pixels.height,
            width,
            height,
            output.as_mut_ptr(),
            stride,
            anime,
        )
    }
    .unwrap();
    (output, timings)
}

fn compare(
    reused: &mut WgpuResampler,
    reference: &mut WgpuResampler,
    pixels: &Arc<PagePixels>,
    width: u32,
    height: u32,
    anime: bool,
) -> ResampleTimings {
    let (actual, timings) = render(reused, pixels, width, height, true, anime);
    let (expected, _) = render(reference, pixels, width, height, false, anime);
    assert_eq!(
        actual, expected,
        "same source, {width}x{height}, anime={anime}"
    );
    timings
}

#[test]
fn same_pixels_reuse_upload_and_generate_only_missing_mips() {
    let (mut reused, mut reference) = pair();
    let pixels = page(513, 385, 0);
    // 单独覆盖已有容量中的逐级补齐，而不被容量重建掩盖。
    reused.get_or_create_source_texture(513, 385, 8);
    let first = compare(&mut reused, &mut reference, &pixels, 128, 96, false);
    assert!(!first.source_reused);
    assert_eq!(first.uploaded_bytes, 513 * 385 * 4);
    assert_eq!(first.mipmap_generated_levels, 2);
    let deeper = compare(&mut reused, &mut reference, &pixels, 64, 48, false);
    assert!(deeper.source_reused);
    assert_eq!(deeper.uploaded_bytes, 0);
    assert_eq!(deeper.upload_ms, 0.0);
    assert_eq!(deeper.mipmap_generated_levels, 1);
    assert_eq!(reused.source_texture_info().generated_mip_levels, 4);
    for anime in [false, true] {
        let larger = compare(&mut reused, &mut reference, &pixels, 300, 225, anime);
        assert!(larger.source_reused);
        assert_eq!(larger.mipmap_generated_levels, 0);
        assert_eq!(larger.mipmap_encode_ms, 0.0);
        assert_eq!(larger.mipmap_submit_ms, 0.0);
        assert_eq!(reused.source_texture_info().generated_mip_levels, 4);
    }
}

#[test]
fn capacity_growth_and_dimension_change_require_fresh_uploads() {
    let (mut reused, mut reference) = pair();
    let pixels = page(513, 385, 12);
    compare(&mut reused, &mut reference, &pixels, 300, 225, false);
    let growing = compare(&mut reused, &mut reference, &pixels, 64, 48, false);
    assert!(!growing.source_reused);
    assert_eq!(growing.uploaded_bytes, 513 * 385 * 4);
    assert_eq!(growing.mipmap_generated_levels, 3);
    let changed = page(129, 97, 33);
    let resized = compare(&mut reused, &mut reference, &changed, 64, 48, false);
    assert!(!resized.source_reused);
    assert_eq!(resized.uploaded_bytes, 129 * 97 * 4);
    assert_eq!(reused.source_texture_info().mip_levels, 2);
}

#[test]
fn background_overwrite_and_enhanced_replacement_cannot_reuse_stale_content() {
    let (mut reused, mut reference) = pair();
    let raw = page(129, 97, 1);
    let enhanced = page(129, 97, 91);
    let cloned_raw = Arc::new((*raw).clone());
    for pixels in [&raw, &enhanced, &raw, &cloned_raw] {
        let timings = compare(&mut reused, &mut reference, pixels, 64, 48, false);
        assert!(!timings.source_reused);
        assert_eq!(timings.uploaded_bytes, 129 * 97 * 4);
    }
    assert!(compare(&mut reused, &mut reference, &cloned_raw, 66, 50, false).source_reused);
}

#[test]
fn mutable_slice_calls_invalidate_owned_identity_even_at_the_same_address() {
    let (mut reused, mut reference) = pair();
    let owned = page(129, 97, 1);
    compare(&mut reused, &mut reference, &owned, 64, 48, false);
    let mut slice = (*owned).clone();
    let pointer = slice.rgba.as_ptr();
    let stride = 64 * 4;
    for byte in [2, 200] {
        slice.rgba.fill(byte);
        assert_eq!(slice.rgba.as_ptr(), pointer);
        let mut actual = vec![0; stride * 48];
        let mut expected = vec![0; stride * 48];
        let timings = reused
            .resample_to_buffer_timed(
                &slice.rgba,
                129,
                97,
                64,
                48,
                actual.as_mut_ptr(),
                stride,
                false,
            )
            .unwrap();
        reference
            .resample_to_buffer(
                &slice.rgba,
                129,
                97,
                64,
                48,
                expected.as_mut_ptr(),
                stride,
                false,
            )
            .unwrap();
        assert!(!timings.source_reused);
        assert_eq!(actual, expected);
    }
    assert!(!compare(&mut reused, &mut reference, &owned, 64, 48, false).source_reused);
}

#[test]
fn weak_identity_does_not_keep_pixels_alive_and_make_mut_forces_upload() {
    let (mut reused, mut reference) = pair();
    let mut pixels = page(129, 97, 0);
    compare(&mut reused, &mut reference, &pixels, 64, 48, false);
    let old_identity = Arc::downgrade(&pixels);
    assert!(Arc::get_mut(&mut pixels).is_none());
    Arc::make_mut(&mut pixels).rgba.fill(200);
    assert!(old_identity.upgrade().is_none());
    assert!(!compare(&mut reused, &mut reference, &pixels, 64, 48, false).source_reused);
    let remaining = Arc::downgrade(&pixels);
    drop(pixels);
    assert!(
        remaining.upgrade().is_none(),
        "renderer must not retain decoded pixel storage"
    );
    let next = page(129, 97, 4);
    assert!(!compare(&mut reused, &mut reference, &next, 64, 48, false).source_reused);
}

#[test]
fn render_page_to_view_reuses_source_texture_across_zooms_and_odd_dims() {
    let (device, queue) = super::tests::init_test_device().expect("GPU tests require an adapter");
    let mut resampler = WgpuResampler::new(device.clone(), queue).unwrap();

    let make_view = |w: u32, h: u32| {
        let tex = device.create_texture(&wgpu::TextureDescriptor {
            label: Some("reuse_view_target"),
            size: wgpu::Extent3d {
                width: w,
                height: h,
                depth_or_array_layers: 1,
            },
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: wgpu::TextureFormat::Bgra8Unorm,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
            view_formats: &[],
        });
        tex.create_view(&wgpu::TextureViewDescriptor::default())
    };

    // 奇数尺寸 1025x769 连续缩放验证直写 TextureView 零重传与按需补齐 mip
    let odd_page = page(1025, 769, 7);
    resampler.get_or_create_source_texture(1025, 769, 8);
    let view_mid = make_view(341, 256);
    let first = resampler
        .render_page_to_view_with_filter(&odd_page, &view_mid, 341, 256, ResampleFilter::Lanczos3)
        .unwrap();
    assert!(!first.source_reused);
    assert_eq!(first.uploaded_bytes, 1025 * 769 * 4);
    assert_eq!(first.mipmap_generated_levels, 1);

    let view_small = make_view(256, 192);
    let second = resampler
        .render_page_to_view_with_filter(&odd_page, &view_small, 256, 192, ResampleFilter::Lanczos3)
        .unwrap();
    assert!(second.source_reused);
    assert_eq!(second.uploaded_bytes, 0);
    assert_eq!(second.upload_ms, 0.0);
    assert_eq!(second.mipmap_generated_levels, 1);

    let view_large = make_view(600, 450);
    let third = resampler
        .render_page_to_view_with_filter(&odd_page, &view_large, 600, 450, ResampleFilter::Anime4K)
        .unwrap();
    assert!(third.source_reused);
    assert_eq!(third.uploaded_bytes, 0);
    assert_eq!(third.upload_ms, 0.0);
    assert_eq!(third.mipmap_generated_levels, 0);
}
