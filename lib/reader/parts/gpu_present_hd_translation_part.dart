part of '../gpu_present_controller.dart';

extension GpcHdTranslationPart on GpuPresentController {
  /// Editable only for the active experimental, fully baked page.
  TranslatedPageLayer? editableTranslationLayer(int index) =>
      _pushedIndex == index && !_originalPreview
      ? _hdTranslations[index]?.layer
      : null;

  @visibleForTesting
  String? translationRasterForProbe(int index) =>
      _injectedTranslationPaths[index];

  File _newLetteringFile() => File(
    p.join(
      Directory.systemTemp.path,
      'rossi_lettered_${const Uuid().v4()}.png',
    ),
  );

  void _retireHdPage(TranslatedHdPage page) {
    _retireLettering(page.editedOrdinary);
    _retireLettering(page.letteredHd);
  }

  void _retireLettering(File? file) {
    if (file == null) return;
    unawaited(_deleteLetteringAfterTrack(file));
  }

  Future<void> _deleteLetteringAfterTrack(File file) async {
    // A native read already submitted to the track must finish before unlink.
    await _trackWrites;
    try {
      await file.delete();
    } on FileSystemException {
      // Scratch files are disposable.
    }
  }

  void _pruneLetteredHd(int visible) {
    for (final entry in _hdTranslations.entries) {
      if (entry.key == visible) continue;
      _retireLettering(entry.value.letteredHd);
      entry.value.letteredHd = null;
      _translatedOutputs.remove(entry.key);
      // Force normal fallback if this page's native slot hasn't been evicted.
      _injectedTranslationPaths.remove(entry.key);
    }
  }

  Future<void> _publishLetteredHd(
    int index,
    TranslatedHdPage page,
    String basePath,
    int epoch,
    bool Function() acceptsWork,
  ) async {
    if (!acceptsWork()) return;
    page.enhancedBasePath = basePath;
    page.enhancedEpoch = epoch;
    // When an edit commits mid-bake the clean base is still valid. Retry with
    // the new text, never send the stale raster again or rerun the SR model.
    while (acceptsWork()) {
      final layer = page.layer;
      final target = _newLetteringFile();
      var adopted = false;
      try {
        final clock = Stopwatch()..start();
        await TranslatedHdPage.bake(
          basePath: basePath,
          layer: layer,
          target: target,
        );
        SuperResolutionLog.add(
          'translated_hd_bake_ms=${clock.elapsedMilliseconds}',
        );
        final published = await _serializeTrack(() async {
          if (!acceptsWork() || !identical(page.layer, layer)) return false;
          if (!await _writeTranslationRaster(index, target.path)) {
            throw StateError('Presenter rejected the relettered page');
          }
          if (!acceptsWork()) return false;
          final previous = page.letteredHd;
          page.letteredHd = target;
          _translatedOutputs[index] = (epoch, target.path);
          adopted = true;
          _retireLettering(previous);
          return true;
        });
        if (!acceptsWork()) return;
        if (!published) {
          // An edit may have already produced the current HD raster.
          if (_bakedOutput(index) == page.letteredHd?.path &&
              page.letteredHd != null) {
            return;
          }
          continue;
        }
        await _recordEnhancedSize(index, target.path, acceptsWork);
        if (!acceptsWork() || !identical(page.layer, layer)) return;
        _markPhase(index, SuperResolutionPagePhase.ready);
        if (await _redrawCurrentPage(index) &&
            acceptsWork() &&
            identical(page.layer, layer) &&
            await _presenterUsesEnhanced(index) == true) {
          _markPhase(index, SuperResolutionPagePhase.applied);
          _upscaleAttempts.remove(index);
        }
        return;
      } finally {
        if (!adopted) _retireLettering(target);
      }
    }
  }

  /// Edit text only; keep the same geometry and cached SR background. These
  /// experimental reader edits are session-local and leave disk OCR untouched.
  Future<bool> editTranslationText({
    required int index,
    required TranslatedPageLayer expected,
    required int box,
    required String text,
  }) async {
    final page = _hdTranslations[index];
    if (page == null ||
        !identical(editableTranslationLayer(index), expected) ||
        box < 0 ||
        box >= expected.boxes.length) {
      return false;
    }
    if (expected.boxes[box].text == text) return true;
    final ticket = ++page.editTicket;
    bool acceptsEdit() =>
        !_disposed &&
        !_openingSource &&
        !_originalPreview &&
        _pushedIndex == index &&
        identical(_hdTranslations[index], page) &&
        !_translationWrites.containsKey(index) &&
        page.editTicket == ticket;
    final layer = expected.withEditedText(box, text);
    final ordinary = _newLetteringFile();
    final hd = _newLetteringFile();
    var adoptedOrdinary = false;
    var adoptedHd = false;
    try {
      await TranslatedHdPage.bake(
        basePath: page.cleanBasePath,
        layer: layer,
        maxSide: page.maxSide,
        target: ordinary,
      );
      if (!acceptsEdit()) return false;
      final epoch = _enhancementEpoch;
      final hdBase = page.enhancedBasePath;
      var canPublishHd =
          _acceptsEnhancement(epoch) &&
          page.enhancedEpoch == epoch &&
          hdBase != null;
      if (canPublishHd) {
        try {
          await TranslatedHdPage.bake(
            basePath: hdBase,
            layer: layer,
            target: hd,
          );
        } catch (error) {
          canPublishHd = false;
          SuperResolutionLog.add(
            'Could not reletter enhanced clean base',
            error: error,
          );
        }
      }
      final ok = await _serializeTrack(() async {
        if (!acceptsEdit()) return false;
        bool useHd =
            canPublishHd &&
            _acceptsEnhancement(epoch) &&
            page.enhancedBasePath == hdBase;
        if (useHd && !await _writeTranslationRaster(index, hd.path)) {
          useHd = false;
        }
        if (!acceptsEdit()) return false;
        if (useHd && !_acceptsEnhancement(epoch)) useHd = false;
        if (!useHd && !await _writeTranslationRaster(index, ordinary.path)) {
          return false;
        }
        if (!acceptsEdit()) return false;
        final oldOrdinary = page.editedOrdinary;
        final oldHd = page.letteredHd;
        page.layer = layer;
        page.editedOrdinary = ordinary;
        page.letteredHd = useHd ? hd : null;
        _bakedTranslations[index] = ordinary.path;
        translationOwnedPages[index] = ordinary.path;
        if (useHd) {
          _translatedOutputs[index] = (epoch, hd.path);
        } else {
          _translatedOutputs.remove(index);
        }
        adoptedOrdinary = true;
        adoptedHd = useHd;
        _retireLettering(oldOrdinary);
        _retireLettering(oldHd);
        return true;
      });
      if (!ok) return false;
      // An older SR redraw may already own the shared texture. Do not drop
      // this edit's redraw merely because that show is still completing.
      await _redrawCurrentPage(index, waitWhileCurrent: acceptsEdit);
      if (!adoptedHd && acceptsEdit()) scheduleAfterTranslationChange();
      return true;
    } catch (error, stack) {
      SuperResolutionLog.add(
        'Could not apply translation edit',
        error: error,
        stackTrace: stack,
      );
      return false;
    } finally {
      if (!adoptedOrdinary) _retireLettering(ordinary);
      if (!adoptedHd) _retireLettering(hd);
    }
  }
}
