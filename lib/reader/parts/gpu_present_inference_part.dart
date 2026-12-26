part of '../gpu_present_controller.dart';

extension GpcInferencePart on GpuPresentController {
  Future<void> _ensureEnhancedForIndex(
    PageSource source,
    int index,
    int targetW,
    int targetH,
  ) async {
    final epoch = _enhancementEpoch;
    final translatedPath = translationOwnedPages[index];
    final baked = _bakedTranslations[index];
    final revision = _translationRevisions[index] ?? 0;
    final hd = _hdTranslations[index];
    if (hd != null && _pushedIndex != index) return;
    if (_translationWrites.containsKey(index) ||
        _unadoptedBaked.contains(index)) {
      return;
    }
    if (translatedPath != null && baked == null) {
      await _reassertTranslatedPage(index, translatedPath);
      return;
    }
    bool acceptsWork() =>
        _acceptsEnhancement(epoch) &&
        _enhancementTargets.contains(index) &&
        identical(_lastPushedSource, source) &&
        (_translationRevisions[index] ?? 0) == revision &&
        (hd == null
            ? translationOwnedPages[index] == translatedPath
            : identical(_hdTranslations[index], hd) && _pushedIndex == index) &&
        !_translationWrites.containsKey(index);
    if (!acceptsWork() ||
        !GpuPresentBridge.isPlatformSupported ||
        _pushedPath != source.path) {
      _logEnhancementBail(index, acceptsWork());
      return;
    }
    final job = (epoch, index, revision);
    if (!_upscaleInProgress.add(job)) return;
    File? tempFile;
    File? tempDenoised;
    File? pendingOutput;
    File? colorizedOutput;
    Directory? compactScratch;
    try {
      if (_pushedIndex == index &&
          (baked == null
              ? !_rawFallbackSlots.contains(index)
              : _injectedTranslationPaths[index] == _bakedOutput(index) &&
                    _bakedOutput(index) != null)) {
        final presenterUses = await _presenterUsesEnhanced(index);
        if (!acceptsWork()) return;
        if (presenterUses == true) {
          // 呈现器自己说这一帧来自超分轨 —— 这与 `_applyEnhancedToPresenter` 里那句
          // 「已超分」是**同一份证据**，只是这一次不用我们动手它就已经换上了
          // （最常见的情形：预超分时注入过，翻过来直接就是超分图）。
          // 不记这一笔，芯片就会停在上一步的「已生成」上，把已经发生的事说小。
          _markPhase(index, SuperResolutionPagePhase.applied);
          return;
        }
        // 判不了（呈现器没就绪 / 上一次呈现已经不是这一页）：不动记账，也不继续，
        // 等下一次呈现再说。
        if (presenterUses == null && baked == null) return;
      }
      final engineProfile = hasSuperResolutionEngineChoice
          ? await RealSrSettings.loadProfile()
          : null;
      final denoiseOptions = await ImageDenoiseSettings.loadOptions();
      final colorJob = _isMangaColorEnabled
          ? await MangaColorizer.active()
          : null;
      final bool forceUpscale = isForceUpscaleEnabled;
      final bool effectiveUpscale = isEffectiveUpscaleEnabled;
      final denoiseCacheKey = await ImageDenoiseSettings.cacheKey(
        denoise: _isDenoiseEnabled,
        options: denoiseOptions,
        upscale: effectiveUpscale,
        upscaleKey:
            engineProfile?.cacheKey ?? await RealSrSettings.loadCacheKey(),
      );
      final cacheKey = colorJob == null
          ? denoiseCacheKey
          : '${denoiseCacheKey}_${colorJob.options.cacheKey}';
      if (!acceptsWork()) return;
      final srCacheDir = await _srCacheDir();
      if (!acceptsWork()) return;
      final digest = baked == null || hd != null
          ? null
          : await sha256.bind(File(baked).openRead()).first;
      if (!acceptsWork()) return;
      final cacheName = digest == null
          ? 'sr_${source.path.hashCode}_${index}_$cacheKey.png'
          : 'translated_sr_${digest}_$cacheKey.png';
      final outPath = p.join(srCacheDir.path, cacheName);
      if (hd == null && await File(outPath).exists()) {
        if (!acceptsWork()) return;
        await _recordEnhancedSize(index, outPath, acceptsWork);
        if (!acceptsWork()) return;
        logger.i('[Rossi AI] 第 $index 页复用模型 $cacheKey 的超分图: $outPath');
        // 产物在盘上 = 这一页有超分图可用了（至于这一帧用没用上，看下一步）。
        if (baked != null) _translatedOutputs[index] = (epoch, outPath);
        _markPhase(index, SuperResolutionPagePhase.ready);
        if (_pushedIndex != index) return;
        SuperResolutionLog.outputReady(outPath, page: index, model: cacheKey);
        await _applyEnhancedToPresenter(
          index,
          outPath,
          targetW,
          targetH,
          acceptsWork,
        );
        return;
      }

      final attempts = _upscaleAttempts[index] ?? 0;
      if (attempts >= GpuPresentController._maxUpscaleAttempts) {
        // 到顶就停下（不再重跑几百毫秒的推理）。这件事界面上必须说出来，
        // 否则用户看到的是「一直停在待超分」；但 `skipped`（无需超分）是另一条
        // 结论，别用「失败」把它盖掉。
        if (_pagePhases[index] != SuperResolutionPagePhase.skipped) {
          _markPhase(index, SuperResolutionPagePhase.failed);
        }
        return;
      }
      final prefetch = _pushedIndex != index;
      if (prefetch) {
        SuperResolutionLog.add('第 ${index + 1} 页：后台预超分开始；$cacheKey');
      }
      final bool canUseLocalOnnxDirect =
          baked == null &&
          source is LocalPageSource &&
          supportsMImageOnnx &&
          (!effectiveUpscale ||
              engineProfile?.engine == SuperResolutionEngine.mimageOnnx);
      String? inputPath =
          hd?.cleanBasePath ?? baked ?? await source.getPageFilePath(index);
      if (!acceptsWork()) return;
      final bool skipTempExtraction =
          colorJob == null &&
          canUseLocalOnnxDirect &&
          _pageSourceSizes[index] != null;
      if (baked == null &&
          !skipTempExtraction &&
          (inputPath == null ||
              !File(inputPath).existsSync() ||
              requiresSuperResolutionDecode(source, index))) {
        final extension = superResolutionInputExtension(source, index);
        SuperResolutionLog.add(
          '第 ${index + 1} 页：准备输入；来源=${source.path}\n'
          '原生解码=${requiresSuperResolutionDecode(source, index)}；输入格式=$extension',
        );
        tempFile = File(
          p.join(srCacheDir.path, 'temp_in_${const Uuid().v4()}$extension'),
        );
        await writeSuperResolutionInput(source, index, tempFile);
        inputPath = tempFile.path;
      }
      if (!acceptsWork()) return;
      // 量一次尺寸，两处用：判阈值（免得同一个文件被读第二遍）与顶栏上显示
      // 「超分后是多少」。量不出来（拿不到路径、格式认不得）就是没有数字，
      // 不编一个出来。
      final inputSize =
          (baked == null ? _pageSourceSizes[index] : null) ??
          (hd != null
              ? await RealSrSuperResolution.imageSizeOf(baked!)
              : inputPath != null
              ? await RealSrSuperResolution.imageSizeOf(inputPath)
              : null);
      if (!acceptsWork()) return;
      if (baked == null) _markSourceSize(index, inputSize);
      final String policyInputPath = inputPath ?? source.path;
      // 用户显式选择两段链时，两段都必须执行；否则缓存键声称包含超分，
      // 实际却因自动阈值只存了 1x 降噪图。
      final isConditional =
          effectiveUpscale &&
          !forceUpscale &&
          !_isDenoiseEnabled &&
          await RealSrSettings.loadConditionalEnabled();
      var shouldUpscaleNow = effectiveUpscale;
      // 条件超分命中时按那条条件的分块走；没开条件才用全局那份。
      // 这条链路以前**两个都不传**，`upscale` 就用签名默认 0 跑了，
      // 于是设置页改分块大小对阅读器实时超分从来没有作用过。
      int? conditionTileSize;
      if (isConditional) {
        final trigger = prefetch
            ? SuperResolutionPolicyTrigger.preload
            : SuperResolutionPolicyTrigger.auto;
        final decision = await RealSrSuperResolution.decidePolicy(
          inputPath: policyInputPath,
          knownSize: inputSize,
          bookPath: source.path,
          trigger: trigger,
          // 条件超分的第一条判据就是「开关开着没有」：这里要传**这本书**的有效值，
          // 传全局的话，一本被单独打开超分的书会卡在「总闸关着」上不动。
          autoUpscaleEnabled: await RealSrBookScope.enabledForActiveLocalBook(),
        );
        if (!acceptsWork()) return;
        if (!decision.shouldRun) {
          shouldUpscaleNow = false;
          final desc = decision.conditionName != null
              ? '命中条件 [${decision.conditionName}]（${decision.reason}）'
              : '原因：${decision.reason}';
          SuperResolutionLog.add('第 ${index + 1} 页：条件超分判定跳过；$desc');
          if (!_isDenoiseEnabled) {
            _markSkipped(index, desc);
            return;
          }
        }
        // `tileSize == null` 是策略侧「这条条件不分块」的表示，落到引擎就是 0。
        conditionTileSize = decision.tileSize;
      } else if (effectiveUpscale && !forceUpscale && !_isDenoiseEnabled) {
        if (!await RealSrSuperResolution.shouldUpscale(
          policyInputPath,
          knownSize: inputSize,
        )) {
          if (!acceptsWork()) return;
          shouldUpscaleNow = false;
          final thresholdLabel = RealSrSettings.effectiveThreshold(
            await RealSrSettings.loadResolutionThreshold(),
          ).label;
          if (!acceptsWork()) return;
          final reason = inputSize == null
              ? '无法解析原图尺寸'
              : '原图已达阈值 $thresholdLabel';
          SuperResolutionLog.add('第 ${index + 1} 页：达到设置的分辨率阈值或无法解析尺寸，跳过超分。');
          if (!_isDenoiseEnabled) {
            _markSkipped(index, reason);
            return;
          }
        }
      }
      if (forceUpscale && shouldUpscaleNow) {
        SuperResolutionLog.add('第 ${index + 1} 页：临时强制超分已开启，无视自动跳过与阈值限制。');
      }
      if (shouldUpscaleNow &&
          !_isDenoiseEnabled &&
          inputSize != null &&
          (forceUpscale || (targetW > 0 && targetH > 0))) {
        final gateScale = engineProfile?.scale ?? 4;
        final gate = evaluateSuperResolutionUpscaleGate(
          sourceWidth: inputSize.width.round(),
          sourceHeight: inputSize.height.round(),
          targetWidth: targetW,
          targetHeight: targetH,
          scaleFactor: gateScale,
          force: forceUpscale,
        );
        if (!gate.shouldRun) {
          shouldUpscaleNow = false;
          final reason = switch (gate.decision) {
            SuperResolutionUpscaleGateDecision.skipInsufficientDisplayGain =>
              '拟合显示尺寸 ${gate.fittedDisplayWidth}x${gate.fittedDisplayHeight} '
                  '不足原图 ${inputSize.width.round()}x${inputSize.height.round()} 的 1.1x',
            SuperResolutionUpscaleGateDecision.skipOutputExceedsPixelCap =>
              '${gateScale}x 输出像素 ${(gate.outputPixels / 1000000).toStringAsFixed(1)} MP '
                  '超过 48 MP 上限',
            SuperResolutionUpscaleGateDecision.skipInvalidDimensions =>
              '输入或视口尺寸非法',
            SuperResolutionUpscaleGateDecision.run => '',
          };
          SuperResolutionLog.add('第 ${index + 1} 页：超分门控跳过；$reason');
          _markSkipped(index, reason);
          return;
        }
      }
      final tileSize = isConditional
          ? (conditionTileSize ?? 0)
          : await RealSrSettings.loadTileSize();
      if (!acceptsWork()) return;
      String? cleanOutput;
      if (hd != null) {
        final size = inputSize;
        final scale = shouldUpscaleNow ? (engineProfile?.scale ?? 4) : 1;
        if (size == null ||
            size.width * size.height * scale * scale > translatedHdMaxPixels) {
          _markPhase(index, SuperResolutionPagePhase.skipped);
          return;
        }
        final cleanDigest = await sha256
            .bind(File(hd.cleanBasePath).openRead())
            .first;
        final recipe = sha256.convert(
          Uint8List.fromList(
            '$cacheKey|$tileSize|${size.width}x${size.height}|$cleanDigest'
                .codeUnits,
          ),
        );
        cleanOutput = p.join(
          srCacheDir.path,
          'translated_clean_v1_$recipe.png',
        );
        if (!acceptsWork()) return;
        if (await File(cleanOutput).exists()) {
          try {
            await _publishLetteredHd(
              index,
              hd,
              cleanOutput,
              epoch,
              acceptsWork,
            );
            return;
          } catch (error) {
            if (!acceptsWork()) return;
            SuperResolutionLog.add(
              'Failed to reuse enhanced clean background',
              error: error,
            );
            // Do not run the model again for a compositor or presenter error.
            rethrow;
          }
        }
        if (hd.maxSide != null) {
          compactScratch = await Directory.systemTemp.createTemp(
            'rossi_sr_clean_',
          );
          inputPath =
              (await hd.prepareInput(compactScratch))?.path ?? inputPath;
        }
        if (!acceptsWork()) return;
      }
      // 旧任务不能覆盖切换模型后产生的缓存，先写独立文件再发布。
      pendingOutput = File(
        p.join(srCacheDir.path, 'pending_${const Uuid().v4()}.png'),
      );
      logger.i('[Rossi AI] 第 $index 页开始超分，模型=$cacheKey');
      SuperResolutionLog.add(
        '第 ${index + 1} 页：开始推理；模型=$cacheKey\n输入=$inputPath',
      );
      _upscaleAttempts[index] = attempts + 1;
      // 真开始推理了才说「超分中」—— `upscale` 之前还有好几道早退。
      _markPhase(index, SuperResolutionPagePhase.running);
      // P0 内存直通路径：当使用 mImage ONNX（或仅启用降噪）时，一次跨桥在 Rust 内存内完成
      // 读归档/解码 → 可选降噪 → 可选超分 → 快速 PNG 落盘，彻底跳过中间 `denoised_*.png`。
      final bool canUseUnifiedOnnxPipeline =
          supportsMImageOnnx &&
          (!shouldUpscaleNow ||
              engineProfile?.engine == SuperResolutionEngine.mimageOnnx);
      final bool produced;
      if (canUseUnifiedOnnxPipeline) {
        produced = await RealSrSuperResolution.enhanceWithMImageOnnxPipeline(
          outputPath: pendingOutput.path,
          localSessionId: canUseLocalOnnxDirect ? source.sessionId : null,
          localPageIndex: canUseLocalOnnxDirect ? index : null,
          inputPath: canUseLocalOnnxDirect ? null : inputPath,
          enableDenoise: _isDenoiseEnabled,
          denoiseOptions: denoiseOptions,
          enableUpscale: shouldUpscaleNow,
          upscaleModel: engineProfile?.mimageModel,
          upscaleTileSize: tileSize,
          shouldRun: acceptsWork,
        );
      } else {
        final String fallbackInput = inputPath ?? policyInputPath;
        var inferenceInput = fallbackInput;
        if (_isDenoiseEnabled) {
          tempDenoised = File(
            p.join(srCacheDir.path, 'denoised_${const Uuid().v4()}.png'),
          );
          final denoised = await RealSrSuperResolution.denoise(
            inputPath: fallbackInput,
            outputPath: shouldUpscaleNow
                ? tempDenoised.path
                : pendingOutput.path,
            options: denoiseOptions,
            shouldRun: acceptsWork,
          );
          if (!acceptsWork()) return;
          if (!denoised) {
            _markPhase(index, SuperResolutionPagePhase.failed);
            SuperResolutionLog.add('第 ${index + 1} 页：降噪模型未就绪或未产出有效图片。');
            return;
          }
          inferenceInput = tempDenoised.path;
        }
        produced = shouldUpscaleNow
            ? await RealSrSuperResolution.upscale(
                inputPath: inferenceInput,
                outputPath: pendingOutput.path,
                engineProfile: engineProfile,
                tileSize: tileSize,
                knownInputSize: inputSize,
                shouldRun: acceptsWork,
              )
            : _isDenoiseEnabled;
      }
      if (!acceptsWork()) {
        SuperResolutionLog.add('第 ${index + 1} 页：任务已过期或处于原图对比，忽略本次结果。');
        return;
      }
      if (produced && colorJob != null) {
        colorizedOutput = File(
          p.join(srCacheDir.path, 'colorized_pending_${const Uuid().v4()}.png'),
        );
        final colorResult = await colorJob.run(
          pendingOutput.path,
          colorizedOutput.path,
          accepts: acceptsWork,
        );
        if (colorResult == MangaColorResult.applied) {
          await pendingOutput.delete();
          await colorizedOutput.rename(pendingOutput.path);
          colorizedOutput = null;
        } else if (colorResult == MangaColorResult.failed) {
          SuperResolutionLog.add('第 ${index + 1} 页：着色失败，保留基础图像结果。');
        }
      }
      if (!produced) {
        _markPhase(index, SuperResolutionPagePhase.failed);
        SuperResolutionLog.add('第 ${index + 1} 页：未产出超分图片，保留当前底图。');
        logger.w('[Rossi AI] 第 $index 页未生成超分图，保留当前底图');
        return;
      }
      if (hd != null) {
        await pendingOutput.rename(cleanOutput!);
        if (!acceptsWork()) return;
        await _publishLetteredHd(index, hd, cleanOutput, epoch, acceptsWork);
        return;
      }
      await pendingOutput.rename(outPath);
      if (!acceptsWork()) return;
      await _recordEnhancedSize(index, outPath, acceptsWork);
      if (!acceptsWork()) return;
      if (baked != null) _translatedOutputs[index] = (epoch, outPath);
      // 产物落盘 = 这一页有超分图了；接下来才谈「有没有换到画面上」。
      _markPhase(index, SuperResolutionPagePhase.ready);
      if (_pushedIndex != index) {
        SuperResolutionLog.outputReady(
          outPath,
          page: index,
          model: cacheKey,
          prefetched: true,
        );
        return;
      }
      SuperResolutionLog.outputReady(outPath, page: index, model: cacheKey);
      await _applyEnhancedToPresenter(
        index,
        outPath,
        targetW,
        targetH,
        acceptsWork,
      );
    } catch (e, s) {
      if (!acceptsWork()) return;
      _markPhase(index, SuperResolutionPagePhase.failed);
      SuperResolutionLog.add('第 ${index + 1} 页：超分失败', error: e, stackTrace: s);
      logger.w('[Rossi AI] 第 $index 页超分执行异常', error: e, stackTrace: s);
    } finally {
      _upscaleInProgress.remove(job);
      try {
        await compactScratch?.delete(recursive: true);
      } on FileSystemException {
        // Non-fatal scratch cleanup.
      }
      for (final file in [
        tempFile,
        tempDenoised,
        pendingOutput,
        colorizedOutput,
      ]) {
        if (file != null) {
          try {
            if (await file.exists()) await file.delete();
          } catch (_) {}
        }
      }
    }
  }
}
