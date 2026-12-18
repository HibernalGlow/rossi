use super::*;
use std::time::Instant;

impl WgpuResampler {
    /// 核心 GPU 着色器渲染函数：在 GPU 上完成等比缩放、Letterbox 居中对齐、着色器滤波，输出到任意给定的 TextureView（支持 WebGPU Surface / 离屏纹理）
    pub fn render_to_view(
        &mut self,
        src_rgba: &[u8],
        src_w: u32,
        src_h: u32,
        target_view: &wgpu::TextureView,
        target_w: u32,
        target_h: u32,
        force_anime4k: bool,
    ) -> Result<()> {
        let filter = self.resolve_filter(force_anime4k);
        self.render_to_view_with_filter(
            src_rgba,
            src_w,
            src_h,
            target_view,
            target_w,
            target_h,
            filter,
        )
    }

    /// 按显式 [`ResampleFilter`]（Lanczos3 / Anime4K / AreaBox）渲染到目标 TextureView。
    pub fn render_to_view_with_filter(
        &mut self,
        src_rgba: &[u8],
        src_w: u32,
        src_h: u32,
        target_view: &wgpu::TextureView,
        target_w: u32,
        target_h: u32,
        filter: ResampleFilter,
    ) -> Result<()> {
        self.render_to_view_timed(
            SourceInput::Slice {
                rgba: src_rgba,
                width: src_w,
                height: src_h,
                is_luma8: false,
            },
            target_view,
            target_w,
            target_h,
            filter,
        )?;
        Ok(())
    }

    fn render_to_view_timed(
        &mut self,
        source_input: SourceInput<'_>,
        target_view: &wgpu::TextureView,
        target_w: u32,
        target_h: u32,
        filter: ResampleFilter,
    ) -> Result<ResampleTimings> {
        let mut timings = ResampleTimings::default();
        if target_w == 0 || target_h == 0 {
            return Ok(timings);
        }

        let (src_w, src_h) = source_input.dimensions();
        let src_w = src_w.max(1);
        let src_h = src_h.max(1);
        let is_luma8 = source_input.is_luma8();

        // 超出单张 GPU 纹理上限（如 >16384 的超长条漫或 4x 超分大图）自动切入无损分块渲染，
        // 避免 panic/abort 也无需降级回 CPU 路径。
        let max_dim = self.device.limits().max_texture_dimension_2d;
        if src_w > max_dim || src_h > max_dim {
            return self.render_tiled_to_view(
                source_input,
                target_view,
                target_w,
                target_h,
                filter,
                max_dim,
            );
        }

        let scale_x = target_w as f32 / src_w as f32;
        let scale_y = target_h as f32 / src_h as f32;
        let scale = scale_x.min(scale_y);

        let render_w = ((src_w as f32 * scale).round() as u32).clamp(1, target_w);
        let render_h = ((src_h as f32 * scale).round() as u32).clamp(1, target_h);

        let offset_x = (target_w.saturating_sub(render_w)) / 2;
        let offset_y = (target_h.saturating_sub(render_h)) / 2;

        let mip_lod = if scale < 1.0 {
            (1.0 / scale).log2().floor().max(0.0)
        } else {
            0.0
        };
        let max_lod = full_mip_levels(src_w, src_h).saturating_sub(1) as f32;
        let sample_lod = mip_lod.min(max_lod);
        let residual_scale = (scale * (2.0f32).powf(sample_lod)).min(1.0);
        let filter_mode = filter.filter_mode_u32();
        let mip_shift = sample_lod.max(0.0) as u32;
        let mip_w = (src_w >> mip_shift).max(1);
        let mip_h = (src_h >> mip_shift).max(1);
        let last_sampled_level = if filter.uses_mipmaps() { mip_shift } else { 0 };

        let source_setup = Instant::now();
        self.get_or_create_source_texture_with_format(
            src_w,
            src_h,
            last_sampled_level + 1,
            is_luma8,
        );
        timings.source_setup_ms = source_setup.elapsed().as_secs_f64() * 1000.0;
        self.upload_source(source_input, src_w, src_h, &mut timings);

        let mut encoder = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                label: Some("rossi_resample_fused_encoder"),
            });

        let (mip_encode_ms, mip_levels_gen) =
            self.encode_mipmaps(&mut encoder, src_w, src_h, last_sampled_level);
        timings.mipmap_encode_ms = mip_encode_ms;
        timings.mipmap_submit_ms = 0.0;
        timings.mipmap_generated_levels = mip_levels_gen;

        let render_encode = Instant::now();
        self.encode_render_passes(
            &mut encoder,
            target_view,
            mip_w,
            mip_h,
            offset_x as f32,
            offset_y as f32,
            render_w as f32,
            render_h as f32,
            render_w,
            target_w,
            target_h,
            scale,
            filter_mode,
            is_luma8,
            0.0,
            sample_lod,
            residual_scale,
            filter,
            None,
            true,
        );
        let command_buffer = encoder.finish();
        timings.render_encode_ms = render_encode.elapsed().as_secs_f64() * 1000.0;
        let render_submit = Instant::now();
        self.queue.submit(std::iter::once(command_buffer));
        timings.render_submit_ms = render_submit.elapsed().as_secs_f64() * 1000.0;
        Ok(timings)
    }

    /// 超大图按需无损分块渲染（Tiled Rendering）：
    /// 将超出纹理尺寸上限的超大原图按 `4096×4096` 块（含 Lanczos3 边界 Halo 与 Mip 相位对齐）
    /// 逐块上传并配合 Scissor Rect 无缝拼合到目标视口，突破 16384 纹理硬上限且把显存峰值锁定在单块内。
    pub(super) fn render_tiled_to_view(
        &mut self,
        source_input: SourceInput<'_>,
        target_view: &wgpu::TextureView,
        target_w: u32,
        target_h: u32,
        filter: ResampleFilter,
        max_dim: u32,
    ) -> Result<ResampleTimings> {
        let mut timings = ResampleTimings::default();
        let (src_w, src_h) = source_input.dimensions();
        let is_luma8 = source_input.is_luma8();
        let bpp = source_input.bytes_per_pixel() as usize;
        let raw = source_input.raw_bytes();
        let src_row_bytes = src_w as usize * bpp;

        let scale_x = target_w as f32 / src_w as f32;
        let scale_y = target_h as f32 / src_h as f32;
        let scale = scale_x.min(scale_y);
        let render_w = ((src_w as f32 * scale).round() as u32).clamp(1, target_w);
        let render_h = ((src_h as f32 * scale).round() as u32).clamp(1, target_h);
        let offset_x = (target_w.saturating_sub(render_w)) / 2;
        let offset_y = (target_h.saturating_sub(render_h)) / 2;

        // 先清零整张目标画布以保证 Letterbox 留白透明
        {
            let mut clear_enc =
                self.device
                    .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                        label: Some("rossi_tiled_clear_encoder"),
                    });
            {
                let _pass = clear_enc.begin_render_pass(&wgpu::RenderPassDescriptor {
                    label: Some("rossi_tiled_clear_pass"),
                    color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                        view: target_view,
                        resolve_target: None,
                        depth_slice: None,
                        ops: wgpu::Operations {
                            load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                            store: wgpu::StoreOp::Store,
                        },
                    })],
                    depth_stencil_attachment: None,
                    timestamp_writes: None,
                    occlusion_query_set: None,
                });
            }
            self.queue.submit(std::iter::once(clear_enc.finish()));
        }

        let mip_lod = if scale < 1.0 {
            (1.0 / scale).log2().floor().max(0.0)
        } else {
            0.0
        };
        let tile_limit = max_dim.min(4096).max(512);
        let max_tile_lod = full_mip_levels(tile_limit, tile_limit).saturating_sub(1) as f32;
        let sample_lod = mip_lod.min(max_tile_lod);
        let residual_scale = (scale * (2.0f32).powf(sample_lod)).min(1.0);
        let mip_shift = sample_lod.max(0.0) as u32;
        let last_sampled_level = if filter.uses_mipmaps() { mip_shift } else { 0 };
        let filter_mode = filter.filter_mode_u32();

        let align = 1u32 << mip_shift.min(10);
        let align_mask = align - 1;
        let halo_mip = ((3.0 / residual_scale).ceil() as u32 + 2).min(12);
        let halo_src = (halo_mip << mip_shift.min(10)).min(tile_limit / 4);
        let max_inner_src = tile_limit.saturating_sub(halo_src * 2).max(256);
        let dst_step = ((max_inner_src as f32 * scale).floor() as u32).max(1);
        let kx = render_w as f32 / (src_w >> mip_shift).max(1) as f32;
        let ky = render_h as f32 / (src_h >> mip_shift).max(1) as f32;
        let tile_residual = (scale * (2.0f32).powf(mip_shift as f32)).min(1.0);

        let mut tile_buf: Vec<u8> = Vec::new();
        let mut dy0 = 0u32;
        while dy0 < render_h {
            let dh = (render_h - dy0).min(dst_step);
            let mut dx0 = 0u32;
            while dx0 < render_w {
                let dw = (render_w - dx0).min(dst_step);

                let raw_sx0 = ((dx0 as f32 / scale).floor() as u32).saturating_sub(halo_src);
                let raw_sy0 = ((dy0 as f32 / scale).floor() as u32).saturating_sub(halo_src);
                let sx0 = raw_sx0 & !align_mask;
                let sy0 = raw_sy0 & !align_mask;
                // 右/下边界按 `2^lod` 向上对齐，与 macOS Metal 分块几何严格一致。
                let want_sx1 = (((dx0 + dw) as f32 / scale).ceil() as u32) + halo_src;
                let want_sy1 = (((dy0 + dh) as f32 / scale).ceil() as u32) + halo_src;
                let sx1 = ((want_sx1 + align_mask) & !align_mask)
                    .min(src_w)
                    .min(sx0 + tile_limit);
                let sy1 = ((want_sy1 + align_mask) & !align_mask)
                    .min(src_h)
                    .min(sy0 + tile_limit);

                let tile_sw = sx1.saturating_sub(sx0).max(1);
                let tile_sh = sy1.saturating_sub(sy0).max(1);
                let tile_row_bytes = tile_sw as usize * bpp;
                tile_buf.resize(tile_row_bytes * tile_sh as usize, 0);

                for row in 0..tile_sh as usize {
                    let src_start = (sy0 as usize + row) * src_row_bytes + sx0 as usize * bpp;
                    let src_end = (src_start + tile_row_bytes).min(raw.len());
                    if src_start < src_end {
                        let copy_len = src_end - src_start;
                        let dst_start = row * tile_row_bytes;
                        tile_buf[dst_start..dst_start + copy_len]
                            .copy_from_slice(&raw[src_start..src_end]);
                    }
                }

                let tile_mip_w = (tile_sw >> mip_shift).max(1);
                let tile_mip_h = (tile_sh >> mip_shift).max(1);

                self.get_or_create_source_texture_with_format(
                    tile_sw,
                    tile_sh,
                    last_sampled_level + 1,
                    is_luma8,
                );
                let tile_input = SourceInput::Slice {
                    rgba: &tile_buf,
                    width: tile_sw,
                    height: tile_sh,
                    is_luma8,
                };
                self.upload_source(tile_input, tile_sw, tile_sh, &mut timings);

                let mut encoder =
                    self.device
                        .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                            label: Some("rossi_tiled_pass_encoder"),
                        });
                let (mip_enc_ms, mip_gen) =
                    self.encode_mipmaps(&mut encoder, tile_sw, tile_sh, last_sampled_level);
                timings.mipmap_encode_ms += mip_enc_ms;
                timings.mipmap_generated_levels += mip_gen;

                let tile_render_w_f = (tile_mip_w as f32 * kx).max(1.0);
                let tile_render_h_f = (tile_mip_h as f32 * ky).max(1.0);
                let tile_offset_x = offset_x as f32 + (sx0 >> mip_shift) as f32 * kx;
                let tile_offset_y = offset_y as f32 + (sy0 >> mip_shift) as f32 * ky;
                let h_offset_x = (offset_x + dx0) as f32 - tile_offset_x;
                let tile_mid_w = dw.max(1);

                let render_encode = Instant::now();
                self.encode_render_passes(
                    &mut encoder,
                    target_view,
                    tile_mip_w,
                    tile_mip_h,
                    tile_offset_x,
                    tile_offset_y,
                    tile_render_w_f,
                    tile_render_h_f,
                    tile_mid_w,
                    target_w,
                    target_h,
                    scale,
                    filter_mode,
                    is_luma8,
                    h_offset_x,
                    mip_shift as f32,
                    tile_residual,
                    filter,
                    Some((offset_x + dx0, offset_y + dy0, dw, dh)),
                    false,
                );
                timings.render_encode_ms += render_encode.elapsed().as_secs_f64() * 1000.0;

                let render_submit = Instant::now();
                self.queue.submit(std::iter::once(encoder.finish()));
                timings.render_submit_ms += render_submit.elapsed().as_secs_f64() * 1000.0;

                dx0 += dst_step;
            }
            dy0 += dst_step;
        }
        Ok(timings)
    }

    /// 编码主渲染 Pass：Anime4K 走单 Pass `fs_main`；Lanczos3 走 2-Pass 可分离滤波
    /// (`fs_lanczos_h` → `Rgba16Float` 中间纹理 → `fs_lanczos_v`)。
    #[allow(clippy::too_many_arguments)]
    fn encode_render_passes(
        &mut self,
        encoder: &mut wgpu::CommandEncoder,
        target_view: &wgpu::TextureView,
        mip_w: u32,
        mip_h: u32,
        offset_x: f32,
        offset_y: f32,
        render_w: f32,
        render_h: f32,
        intermediate_w: u32,
        target_w: u32,
        target_h: u32,
        scale: f32,
        filter_mode: u32,
        is_luma8: bool,
        h_offset_x: f32,
        sample_lod: f32,
        residual_scale: f32,
        filter: ResampleFilter,
        scissor: Option<(u32, u32, u32, u32)>,
        clear_target: bool,
    ) {
        let src_view = self
            .source_cache
            .as_ref()
            .unwrap()
            .texture
            .create_view(&wgpu::TextureViewDescriptor::default());

        let uniforms = ResampleUniforms {
            src_width: mip_w as f32,
            src_height: mip_h as f32,
            render_offset_x: offset_x,
            render_offset_y: offset_y,
            render_width: render_w,
            render_height: render_h,
            target_width: target_w as f32,
            target_height: target_h as f32,
            scale,
            filter_mode,
            is_luma8: if is_luma8 { 1 } else { 0 },
            h_offset_x,
            sample_lod,
            residual_scale,
            mip_linear_light: u32::from(self.color_config.linear_light_mipmaps),
            luma_trc_gamma: self.color_config.normalized_luma_gamma(),
        };

        let uniform_buffer = self
            .device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("rossi_resample_uniform_buf"),
                contents: bytemuck::bytes_of(&uniforms),
                usage: wgpu::BufferUsages::UNIFORM,
            });

        let src_bind_group = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("rossi_resample_src_bg"),
            layout: &self.bind_group_layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: wgpu::BindingResource::TextureView(&src_view),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: wgpu::BindingResource::Sampler(&self.sampler),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: uniform_buffer.as_entire_binding(),
                },
            ],
        });

        let target_load = if clear_target {
            wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT)
        } else {
            wgpu::LoadOp::Load
        };

        if !filter.uses_separable_lanczos() {
            let pass_label = match filter {
                ResampleFilter::Anime4K => "rossi_anime4k_render_pass",
                ResampleFilter::AreaBox => "rossi_area_box_render_pass",
                ResampleFilter::Lanczos3 => "rossi_resample_single_pass",
            };
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some(pass_label),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: target_view,
                    resolve_target: None,
                    depth_slice: None,
                    ops: wgpu::Operations {
                        load: target_load,
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: None,
                timestamp_writes: None,
                occlusion_query_set: None,
            });
            if let Some((sx, sy, sw, sh)) = scissor {
                pass.set_scissor_rect(sx, sy, sw, sh);
            }
            pass.set_pipeline(&self.pipeline);
            pass.set_bind_group(0, &src_bind_group, &[]);
            pass.draw(0..3, 0..1);
            return;
        }

        // 2-Pass 可分离 Lanczos3：水平 1D → Rgba16Float 中间纹理 → 垂直 1D + Letterbox
        let mid_view = self
            .get_or_create_intermediate(intermediate_w.max(1), mip_h)
            .texture
            .create_view(&wgpu::TextureViewDescriptor::default());

        {
            let mut pass_h = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("rossi_lanczos_h_pass"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &mid_view,
                    resolve_target: None,
                    depth_slice: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: None,
                timestamp_writes: None,
                occlusion_query_set: None,
            });
            pass_h.set_pipeline(&self.lanczos_h_pipeline);
            pass_h.set_bind_group(0, &src_bind_group, &[]);
            pass_h.draw(0..3, 0..1);
        }

        let mid_bind_group = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("rossi_lanczos_v_bg"),
            layout: &self.bind_group_layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: wgpu::BindingResource::TextureView(&mid_view),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: wgpu::BindingResource::Sampler(&self.sampler),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: uniform_buffer.as_entire_binding(),
                },
            ],
        });

        {
            let mut pass_v = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("rossi_lanczos_v_pass"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: target_view,
                    resolve_target: None,
                    depth_slice: None,
                    ops: wgpu::Operations {
                        load: target_load,
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: None,
                timestamp_writes: None,
                occlusion_query_set: None,
            });
            if let Some((sx, sy, sw, sh)) = scissor {
                pass_v.set_scissor_rect(sx, sy, sw, sh);
            }
            pass_v.set_pipeline(&self.lanczos_v_pipeline);
            pass_v.set_bind_group(0, &mid_bind_group, &[]);
            pass_v.draw(0..3, 0..1);
        }
    }

    /// 离屏重采样：在 GPU 上渲染完成后，将结果写出到内存缓冲区（如 CVPixelBuffer / 共享内存）
    pub fn resample_to_buffer(
        &mut self,
        src_rgba: &[u8],
        src_w: u32,
        src_h: u32,
        target_w: u32,
        target_h: u32,
        dst_ptr: *mut u8,
        dst_stride: usize,
        force_anime4k: bool,
    ) -> Result<()> {
        let filter = self.resolve_filter(force_anime4k);
        self.resample_to_buffer_with_filter(
            src_rgba,
            src_w,
            src_h,
            target_w,
            target_h,
            dst_ptr,
            dst_stride,
            filter,
        )
    }

    /// 按显式 [`ResampleFilter`]（Lanczos3 / Anime4K / AreaBox）离屏重采样并回读到内存缓冲区。
    pub fn resample_to_buffer_with_filter(
        &mut self,
        src_rgba: &[u8],
        src_w: u32,
        src_h: u32,
        target_w: u32,
        target_h: u32,
        dst_ptr: *mut u8,
        dst_stride: usize,
        filter: ResampleFilter,
    ) -> Result<()> {
        self.resample_source_to_buffer(
            SourceInput::Slice {
                rgba: src_rgba,
                width: src_w,
                height: src_h,
                is_luma8: false,
            },
            target_w,
            target_h,
            dst_ptr,
            dst_stride,
            filter,
        )?;
        Ok(())
    }

    pub fn resample_to_buffer_timed(
        &mut self,
        src_rgba: &[u8],
        src_w: u32,
        src_h: u32,
        target_w: u32,
        target_h: u32,
        dst_ptr: *mut u8,
        dst_stride: usize,
        force_anime4k: bool,
    ) -> Result<ResampleTimings> {
        let filter = self.resolve_filter(force_anime4k);
        self.resample_source_to_buffer(
            SourceInput::Slice {
                rgba: src_rgba,
                width: src_w,
                height: src_h,
                is_luma8: false,
            },
            target_w,
            target_h,
            dst_ptr,
            dst_stride,
            filter,
        )
    }

    /// 不可变共享像素允许复用上次上传的内容。纹理只保存 Weak 身份。
    #[cfg(not(target_arch = "wasm32"))]
    pub fn resample_page_to_buffer_timed(
        &mut self,
        pixels: &Arc<wulfperl::decode::PagePixels>,
        target_w: u32,
        target_h: u32,
        dst_ptr: *mut u8,
        dst_stride: usize,
        force_anime4k: bool,
    ) -> Result<ResampleTimings> {
        let filter = self.resolve_filter(force_anime4k);
        self.resample_source_to_buffer(
            SourceInput::Page(pixels),
            target_w,
            target_h,
            dst_ptr,
            dst_stride,
            filter,
        )
    }

    fn resample_source_to_buffer(
        &mut self,
        source_input: SourceInput<'_>,
        target_w: u32,
        target_h: u32,
        dst_ptr: *mut u8,
        dst_stride: usize,
        filter: ResampleFilter,
    ) -> Result<ResampleTimings> {
        let total = Instant::now();
        if target_w == 0 || target_h == 0 {
            return Ok(ResampleTimings::default());
        }

        let (src_w, src_h) = source_input.dimensions();
        let src_w = src_w.max(1);
        let src_h = src_h.max(1);
        let is_luma8 = source_input.is_luma8();
        let max_dim = self.device.limits().max_texture_dimension_2d;

        let target_setup = Instant::now();
        let target_view = self
            .get_or_create_target(target_w, target_h)
            .texture
            .create_view(&wgpu::TextureViewDescriptor::default());
        let target_setup_ms = target_setup.elapsed().as_secs_f64() * 1000.0;

        let mut timings = if src_w > max_dim || src_h > max_dim {
            let mut t = self.render_tiled_to_view(
                source_input,
                &target_view,
                target_w,
                target_h,
                filter,
                max_dim,
            )?;
            t.target_setup_ms = target_setup_ms;

            let target = self.target_cache.as_ref().unwrap();
            let readback_encode = Instant::now();
            let mut encoder = self
                .device
                .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                    label: Some("rossi_tiled_readback_encoder"),
                });
            encoder.copy_texture_to_buffer(
                wgpu::TexelCopyTextureInfo {
                    texture: &target.texture,
                    mip_level: 0,
                    origin: wgpu::Origin3d::ZERO,
                    aspect: wgpu::TextureAspect::All,
                },
                wgpu::TexelCopyBufferInfo {
                    buffer: &target.staging_buffer,
                    layout: wgpu::TexelCopyBufferLayout {
                        offset: 0,
                        bytes_per_row: Some(target.padded_bytes_per_row),
                        rows_per_image: Some(target_h),
                    },
                },
                wgpu::Extent3d {
                    width: target_w,
                    height: target_h,
                    depth_or_array_layers: 1,
                },
            );
            let cmd = encoder.finish();
            t.readback_encode_ms = readback_encode.elapsed().as_secs_f64() * 1000.0;
            let readback_submit = Instant::now();
            self.queue.submit(std::iter::once(cmd));
            t.readback_submit_ms = readback_submit.elapsed().as_secs_f64() * 1000.0;
            t
        } else {
            let scale_x = target_w as f32 / src_w as f32;
            let scale_y = target_h as f32 / src_h as f32;
            let scale = scale_x.min(scale_y);
            let render_w = ((src_w as f32 * scale).round() as u32).clamp(1, target_w);
            let render_h = ((src_h as f32 * scale).round() as u32).clamp(1, target_h);
            let offset_x = (target_w.saturating_sub(render_w)) / 2;
            let offset_y = (target_h.saturating_sub(render_h)) / 2;
            let mip_lod = if scale < 1.0 {
                (1.0 / scale).log2().floor().max(0.0)
            } else {
                0.0
            };
            let max_lod = full_mip_levels(src_w, src_h).saturating_sub(1) as f32;
            let sample_lod = mip_lod.min(max_lod);
            let residual_scale = (scale * (2.0f32).powf(sample_lod)).min(1.0);
            let filter_mode = filter.filter_mode_u32();
            let mip_shift = sample_lod.max(0.0) as u32;
            let mip_w = (src_w >> mip_shift).max(1);
            let mip_h = (src_h >> mip_shift).max(1);
            let last_sampled_level = if filter.uses_mipmaps() { mip_shift } else { 0 };

            let mut t = ResampleTimings {
                target_setup_ms,
                ..Default::default()
            };

            let source_setup = Instant::now();
            self.get_or_create_source_texture_with_format(
                src_w,
                src_h,
                last_sampled_level + 1,
                is_luma8,
            );
            t.source_setup_ms = source_setup.elapsed().as_secs_f64() * 1000.0;
            self.upload_source(source_input, src_w, src_h, &mut t);

            // 单次 CommandEncoder 合并：Mip 生成 + 滤波 Pass + Staging 拷贝 → 单次 queue.submit
            let mut encoder = self
                .device
                .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                    label: Some("rossi_fused_offscreen_encoder"),
                });

            let (mip_encode_ms, mip_levels_gen) =
                self.encode_mipmaps(&mut encoder, src_w, src_h, last_sampled_level);
            t.mipmap_encode_ms = mip_encode_ms;
            t.mipmap_submit_ms = 0.0;
            t.mipmap_generated_levels = mip_levels_gen;

            let render_encode = Instant::now();
            self.encode_render_passes(
                &mut encoder,
                &target_view,
                mip_w,
                mip_h,
                offset_x as f32,
                offset_y as f32,
                render_w as f32,
                render_h as f32,
                render_w,
                target_w,
                target_h,
                scale,
                filter_mode,
                is_luma8,
                0.0,
                sample_lod,
                residual_scale,
                filter,
                None,
                true,
            );
            t.render_encode_ms = render_encode.elapsed().as_secs_f64() * 1000.0;

            let target = self.target_cache.as_ref().unwrap();
            let readback_encode = Instant::now();
            encoder.copy_texture_to_buffer(
                wgpu::TexelCopyTextureInfo {
                    texture: &target.texture,
                    mip_level: 0,
                    origin: wgpu::Origin3d::ZERO,
                    aspect: wgpu::TextureAspect::All,
                },
                wgpu::TexelCopyBufferInfo {
                    buffer: &target.staging_buffer,
                    layout: wgpu::TexelCopyBufferLayout {
                        offset: 0,
                        bytes_per_row: Some(target.padded_bytes_per_row),
                        rows_per_image: Some(target_h),
                    },
                },
                wgpu::Extent3d {
                    width: target_w,
                    height: target_h,
                    depth_or_array_layers: 1,
                },
            );
            let command_buffer = encoder.finish();
            t.readback_encode_ms = readback_encode.elapsed().as_secs_f64() * 1000.0;
            let readback_submit = Instant::now();
            self.queue.submit(std::iter::once(command_buffer));
            t.readback_submit_ms = readback_submit.elapsed().as_secs_f64() * 1000.0;
            t
        };

        // ⑤ 同步等待 staging_buffer 可读，再由 CPU 复制到目标 CVPixelBuffer。
        let target = self.target_cache.as_ref().unwrap();
        let buffer_slice = target.staging_buffer.slice(..);
        let wait = Instant::now();
        let (tx, rx) = std::sync::mpsc::channel();
        buffer_slice.map_async(wgpu::MapMode::Read, move |res| {
            let _ = tx.send(res);
        });

        let _ = self.device.poll(wgpu::PollType::wait_indefinitely());

        rx.recv()
            .map_err(|e| anyhow!("接收 buffer map 信号失败: {e}"))?
            .map_err(|e| anyhow!("映射 staging buffer 失败: {e:?}"))?;
        timings.gpu_wait_ms = wait.elapsed().as_secs_f64() * 1000.0;

        {
            let cpu_copy = Instant::now();
            let mapped = buffer_slice.get_mapped_range();
            let row_bytes = (target_w * 4) as usize;
            let padded_stride = target.padded_bytes_per_row as usize;

            unsafe {
                for y in 0..target_h as usize {
                    let src_row = &mapped[y * padded_stride..y * padded_stride + row_bytes];
                    let dst_row = dst_ptr.add(y * dst_stride);
                    std::ptr::copy_nonoverlapping(src_row.as_ptr(), dst_row, row_bytes);

                    if dst_stride > row_bytes {
                        let pad_start = dst_row.add(row_bytes);
                        let pad_len = dst_stride - row_bytes;
                        std::ptr::write_bytes(pad_start, 0, pad_len);
                    }
                }
            }
            timings.cpu_copy_ms = cpu_copy.elapsed().as_secs_f64() * 1000.0;
        }

        target.staging_buffer.unmap();
        timings.total_ms = total.elapsed().as_secs_f64() * 1000.0;
        Ok(timings)
    }
}
