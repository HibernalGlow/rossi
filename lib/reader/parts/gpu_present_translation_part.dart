part of '../gpu_present_controller.dart';

extension GpcTranslationPart on GpuPresentController {
  // Open and all managed writes share the same barrier. A guard alone cannot
  // take back a native write that has already been sent to the presenter.
  Future<T> _serializeTrack<T>(Future<T> Function() action) {
    final operation = _trackWrites.then((_) => action());
    _trackWrites = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  // Call only while holding the track barrier. Clear the mirror before the
  // await: a redraw that happens during native upload must reconcile the
  // slot, not assume that it still contains the previous ordinary raster.
  Future<bool> _writeTranslationRaster(
    int index,
    String path, {
    int? width,
    int? height,
  }) async {
    _injectedTranslationPaths.remove(index);
    if (!await setEnhancedImage(index, path, width: width, height: height)) {
      return false;
    }
    _injectedTranslationPaths[index] = path;
    return true;
  }

  /// Publish a complete translated page, a legacy erased base, or the original.
  /// Supersede older jobs before sending the replacement across the bridge.
  Future<bool> replaceTranslationImage({
    required PageSource source,
    required int index,
    required String path,
    required bool translated,
    required bool baked,
    TranslatedHdPage? hdPage,
    required bool Function() isCurrent,
  }) async {
    bool forCurrentBook() =>
        !_disposed &&
        !_openingSource &&
        identical(_lastPushedSource, source) &&
        isCurrent();
    if (!forCurrentBook()) return false;
    final revision = ++_translationRevision;
    _translationWrites[index] = revision;
    _translationRevisions[index] = revision;
    bool acceptsWrite() =>
        forCurrentBook() && _translationWrites[index] == revision;
    try {
      return await _serializeTrack(() async {
        if (!acceptsWrite() || !await _writeTranslationRaster(index, path)) {
          return false;
        }
        if (!acceptsWrite()) return false;
        _translatedOutputs.remove(index);
        final previousHd = _hdTranslations.remove(index);
        if (previousHd != null) _retireHdPage(previousHd);
        if (translated && baked && hdPage != null) {
          _hdTranslations[index] = hdPage;
        }
        if (translated) {
          translationOwnedPages[index] = path;
          _rawFallbackSlots.remove(index);
        } else {
          translationOwnedPages.remove(index);
          _injectedTranslationPaths.remove(index);
          // This slot now contains the original, not a successful SR output.
          _rawFallbackSlots.add(index);
        }
        if (translated && baked) {
          _bakedTranslations[index] = path;
          _unadoptedBaked.add(index);
        } else {
          _bakedTranslations.remove(index);
          _unadoptedBaked.remove(index);
        }
        _resetEnhancementForTranslation(index);
        return true;
      });
    } finally {
      if (_translationWrites[index] == revision) {
        _translationWrites.remove(index);
      }
    }
  }

  void clearTranslationOwnership() {
    _enhancementEpoch++;
    _enhancementQueue.clear();
    translationOwnedPages.clear();
    _bakedTranslations.clear();
    for (final page in _hdTranslations.values) {
      _retireHdPage(page);
    }
    _hdTranslations.clear();
    _unadoptedBaked.clear();
    _translatedOutputs.clear();
    _translationWrites.clear();
    _translationRevisions.clear();
  }

  void _resetEnhancementForTranslation(int index) {
    _upscaleAttempts.remove(index);
    _mutate(() {
      _pagePhases.remove(index);
      _pageSkipReasons.remove(index);
      _pageEnhancedSizes.remove(index);
      _enhancedSizeProbed.remove(index);
      _pageStatusRevision++;
    });
  }

  /// Release post-translation SR only when the base was accepted for display.
  void adoptTranslationImage(int index) {
    _unadoptedBaked.remove(index);
    scheduleAfterTranslationChange();
  }

  /// Run only after the base image has been handed to the presenter.
  void scheduleAfterTranslationChange() {
    final source = _lastPushedSource;
    final index = _pushedIndex;
    if (!_enhancementEnabled ||
        _originalPreview ||
        source == null ||
        index == null) {
      return;
    }
    unawaited(
      _scheduleEnhancements(
        source,
        index,
        _pushedWidth ?? 0,
        _pushedHeight ?? 0,
      ),
    );
  }

  String? _bakedOutput(int index) {
    final output = _translatedOutputs[index];
    return _enhancementEnabled && output?.$1 == _enhancementEpoch
        ? output?.$2
        : null;
  }

  // User preview is distinct from suppressing the SR track on untranslated
  // pages when SR is off. A translated page still needs that same native slot.
  Future<bool> _syncNativePreview(int? index) async {
    final bypass =
        _originalPreview ||
        (!_enhancementEnabled && !translationOwnedPages.containsKey(index));
    if (_nativeBypass == bypass) return true;
    final ok = await _bridge.setOriginalPreview(active: bypass);
    if (ok) _nativeBypass = bypass;
    return ok;
  }

  Future<void> _restoreBakedTrackBeforeShow(int index) async {
    final path = _bakedTranslations[index];
    if (path == null || _originalPreview) return;
    if (_injectedTranslationPaths[index] == (_bakedOutput(index) ?? path)) {
      return;
    }
    await _writeTranslationFallback(index, path);
  }

  /// A retained slot can be evicted by native preloading. Restore the latest
  /// output for this revision, not the original or a different revision.
  Future<void> _reassertTranslatedPage(int index, String path) async {
    final source = _lastPushedSource;
    if (_pushedIndex != index || _originalPreview) return;
    final revision = _translationRevisions[index];
    if (await _presenterUsesEnhanced(index) != false ||
        _pushedIndex != index ||
        !identical(source, _lastPushedSource) ||
        revision != _translationRevisions[index]) {
      return;
    }
    if (await _writeTranslationFallback(index, path)) {
      await _redrawCurrentPage(index);
    }
  }

  Future<bool> _writeTranslationFallback(int index, String base) {
    final revision = _translationRevisions[index];
    final source = _lastPushedSource;
    return _serializeTrack(() async {
      if (_disposed ||
          _openingSource ||
          _originalPreview ||
          !identical(source, _lastPushedSource) ||
          revision != _translationRevisions[index] ||
          _translationWrites.containsKey(index) ||
          translationOwnedPages[index] != base) {
        return false;
      }
      final output = _bakedOutput(index);
      if (output != null &&
          await _writeTranslationRaster(index, output) &&
          _bakedOutput(index) == output) {
        return true;
      }
      return _writeTranslationRaster(index, base);
    });
  }
}
