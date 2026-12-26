import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_primitives.dart';
import 'package:zephyr/page/setting/real_sr/service/image_denoise_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/online_image_processing.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/page/setting/real_sr/widgets/super_resolution_engine_settings.dart';
import 'package:zephyr/page/setting/real_sr/widgets/upscale_conditions_card.dart';
import 'package:zephyr/service/reader/reader_session_coordinator.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/widgets/expressive/expressive_blob.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 「AI 超分辨率」这一节 —— 阅读设置面板与工作台控制面板卡片**共用的一份实现**。
///
/// 面板里是**两条**开关，作用域不同，别混：
/// - 「本书」：写这本书自己的覆盖（`RealSrBookScope`），关掉只影响这本书，
///   别的书仍按全局走；重开这本书仍是你上次的选择。
/// - 「全局」：与设置页「自动超分」同一条（`realsr_auto_upscale`），所有书的默认。
class SuperResolutionSection extends StatefulWidget {
  const SuperResolutionSection({super.key, this.showTitle = true});

  /// `false` = 不画本节标题行（控制面板那张卡自己的标题已经是这句话）。
  final bool showTitle;

  @override
  State<SuperResolutionSection> createState() => SuperResolutionSectionState();
}

class SuperResolutionSectionState extends State<SuperResolutionSection> {
  bool _loading = true;
  int _loadRevision = 0;

  /// 这本书最终是否超分（覆盖 ?? 全局）。本地书以呈现器的实时值为准。
  bool _bookEnabled = false;
  bool _denoiseEnabled = false;
  bool _denoiseModelReady = false;

  /// 全局那条总闸（所有书的默认）。
  bool _globalEnabled = false;

  RealSrResolutionThreshold _threshold = RealSrResolutionThreshold.p720;
  bool _modelReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    // 另一处拨了同一条（顶栏芯片 / 全局设置 / 卡片）要跟着刷新，别两颗控件各说各话。
    RealSrBookScope.changes.addListener(_onScopeChanged);
    ImageDenoiseSettings.changes.addListener(_onScopeChanged);
    RealSrSettings.thresholdChanges.addListener(_onScopeChanged);
    RealSrForceUpscale.instance.addListener(_onScopeChanged);
    // 开书 / 关书会改「本书」这颗该不该亮着 —— 卡片住在面板里，
    // 书是在另一条泳道里开的，只能靠会话中枢通知。
    ReaderSessionCoordinator.instance.addListener(_onScopeChanged);
  }

  @override
  void dispose() {
    RealSrBookScope.changes.removeListener(_onScopeChanged);
    ImageDenoiseSettings.changes.removeListener(_onScopeChanged);
    RealSrSettings.thresholdChanges.removeListener(_onScopeChanged);
    RealSrForceUpscale.instance.removeListener(_onScopeChanged);
    ReaderSessionCoordinator.instance.removeListener(_onScopeChanged);
    super.dispose();
  }

  void _onScopeChanged() {
    if (mounted) unawaited(_load());
  }

  /// 当前这本书的身份；没有可信会话时为 null（= 跟随全局）。
  String? get _bookKey => activeReaderBookKey();

  /// 有没有一本「拨了会生效」的书。没有就灰显，而不是藏起来 ——
  /// 藏起来用户会以为这个版本没有书级开关。
  bool get _hasBook => _bookKey != null;

  Future<void> _load() async {
    final revision = ++_loadRevision;
    final bookKey = _bookKey;
    try {
      final global = await RealSrSettings.loadAutoUpscale();
      final book = await RealSrBookScope.enabledFor(bookKey);
      final denoise = await ImageDenoiseSettings.enabledFor(bookKey);
      final denoiseModelReady =
          await RealSrSuperResolution.isDenoiseModelAvailable();
      final threshold = await RealSrSettings.loadResolutionThreshold();
      final modelReady = await RealSrSuperResolution.isAvailable;
      if (!mounted || revision != _loadRevision || bookKey != _bookKey) return;
      setState(() {
        _globalEnabled = global;
        _bookEnabled = book;
        _denoiseEnabled = denoise;
        _denoiseModelReady = denoiseModelReady;
        _threshold = threshold;
        _modelReady = modelReady;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setBookUpscale(bool value) async {
    setState(() => _bookEnabled = value);
    try {
      await RealSrBookScope.save(_bookKey, value);
      // 本地书：呈现器立刻跟随（写覆盖那条链也会通知，但带着明确的值更直接）。
      final presenter = ReaderSessionCoordinator.instance.localSource == null
          ? null
          : LocalReadSession.instance.presenter;
      if (presenter != null) await presenter.setUpscaleEnabled(value);
    } catch (_) {}
  }

  Future<void> _setBookMode(ImageEnhancementMode mode) async {
    final key = _bookKey;
    setState(() {
      _bookEnabled = mode.usesUpscale;
      _denoiseEnabled = mode.usesDenoise;
    });
    await RealSrBookScope.save(key, mode.usesUpscale);
    await ImageDenoiseSettings.saveFor(key, mode.usesDenoise);
    final presenter =
        key != _bookKey || ReaderSessionCoordinator.instance.localSource == null
        ? null
        : LocalReadSession.instance.presenter;
    if (presenter != null) {
      await presenter.setUpscaleEnabled(mode.usesUpscale);
      await presenter.setDenoiseEnabled(mode.usesDenoise);
    }
  }

  Future<void> _setGlobalUpscale(bool value) async {
    setState(() => _globalEnabled = value);
    try {
      await RealSrSettings.saveAutoUpscale(value);
      // 本书没有自己的覆盖时，呈现器会经 `RealSrBookScope.changes` 当场跟随；
      // 有覆盖的书不受影响 —— 这正是「本书」与「全局」的区分。
    } catch (_) {}
  }

  Future<void> _setThreshold(RealSrResolutionThreshold value) async {
    setState(() => _threshold = value);
    try {
      await RealSrSettings.saveResolutionThreshold(value);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final presenter = ReaderSessionCoordinator.instance.localSource == null
        ? null
        : LocalReadSession.instance.presenter;
    final presenterReady = presenter != null && presenter.canPresent;
    final hasEngineChoice = hasSuperResolutionEngineChoice;
    final hasBook = _hasBook;

    Widget section() {
      final effectiveBookUpscale = presenterReady
          ? presenter.isUpscaleEnabled
          : _bookEnabled;
      final cardItems = <Widget>[
        if (!_loading && hasBook && supportsMImageOnnx)
          SettingsDropdownTile<ImageEnhancementMode>(
            title: t.reader.bookImageProcessing,
            subtitle: _denoiseEnabled && !_denoiseModelReady
                ? t.reader.denoiseModelMissing
                : t.reader.denoiseOriginalSafeBefore,
            icon: AppGlyphs.wand,
            badgeShape: ExpressiveButtonShape.flower,
            badgeTone: ExpressiveTone.tertiary,
            value: ImageEnhancementMode.fromStages(
              denoise: presenterReady
                  ? presenter.isDenoiseEnabled
                  : _denoiseEnabled,
              upscale: effectiveBookUpscale,
            ),
            values: ImageEnhancementMode.values,
            labelOf: (mode) => mode.label,
            onChanged: _setBookMode,
          ),
        if (!_loading)
          SettingsSwitchTile(
            title: t.reader.bookEnableAiUpscale,
            subtitle: !hasBook
                ? t.reader.noBookOpenYet
                : _modelReady
                ? t.reader.onlyThisBookGlobalOthers
                : t.reader.onlyThisBookAskFirst,
            icon: AppGlyphs.sparkle,
            badgeShape: ExpressiveButtonShape.sunny,
            badgeTone: ExpressiveTone.primary,
            value: effectiveBookUpscale,
            disabled: !hasBook,
            onChanged: _setBookUpscale,
          ),
        if (hasBook && !presenterReady)
          ValueListenableBuilder(
            valueListenable: OnlineImageProcessing.originalPreview,
            builder: (_, _, _) => SettingsSwitchTile(
              title: t.reader.compareOriginal,
              subtitle: t.reader.peekBackToOriginal,
              icon: AppGlyphs.split,
              badgeShape: ExpressiveButtonShape.gem,
              badgeTone: ExpressiveTone.secondary,
              value: OnlineImageProcessing.previewsOriginal(_bookKey),
              onChanged: (v) =>
                  OnlineImageProcessing.setOriginalPreview(_bookKey, v),
            ),
          ),
        if (presenterReady) ...[
          SettingsAnimatedCollapse(
            isExpanded:
                presenter.isEffectiveUpscaleEnabled ||
                presenter.isDenoiseEnabled,
            child: SettingsSwitchTile(
              title: t.reader.compareOriginal,
              subtitle: t.reader.peekOriginalBriefly,
              icon: AppGlyphs.split,
              badgeShape: ExpressiveButtonShape.gem,
              badgeTone: ExpressiveTone.secondary,
              value: presenter.isOriginalPreview,
              onChanged: presenter.setOriginalPreview,
            ),
          ),
        ],
        if (!_loading)
          SettingsSwitchTile(
            title: t.realSr.autoUpscale,
            subtitle: _globalEnabled
                ? t.reader.allBooksDefaultShared
                : t.reader.allBooksDefaultCurrentlyOff,
            icon: AppGlyphs.rocket,
            badgeShape: ExpressiveButtonShape.clover8Leaf,
            badgeTone: ExpressiveTone.primary,
            value: _globalEnabled,
            onChanged: _setGlobalUpscale,
          ),
        if (!_loading)
          SettingsDropdownTile<RealSrResolutionThreshold>(
            title: t.realSr.resolutionThreshold,
            subtitle: t.realSr.resolutionThresholdSubtitle,
            icon: AppGlyphs.aspectRatio,
            badgeShape: ExpressiveButtonShape.pentagon,
            badgeTone: ExpressiveTone.secondary,
            value: RealSrSettings.effectiveThreshold(_threshold),
            values: RealSrSettings.availableThresholds,
            labelOf: (threshold) => threshold.label,
            onChanged: _setThreshold,
          ),
      ];

      if (cardItems.isEmpty && !hasEngineChoice) return const SizedBox.shrink();

      return SettingsSection(
        title: t.reader.aiSuperResolution,
        icon: AppGlyphs.sparkle,
        showTitle: widget.showTitle,
        children: [
          SettingsCardGroup(
            seed: expressiveBlobSeed('sr_core_controls'),
            children: cardItems,
          ),
          if (hasEngineChoice) ...[
            // 底色走 ExpressivePatchBackdrop（根为 Material），
            // 内部 ExpansionTile 的水波直接画在该 Material 上，并带撞色几何贴片。
            ExpressivePatchBackdrop(
              seed: expressiveBlobSeed('sr_engine_backdrop'),
              tone: ExpressiveTone.sunken,
              active: _globalEnabled || effectiveBookUpscale,
              intensity: 0.95,
              borderRadius: expressiveCornerMd,
              padding: const EdgeInsets.all(14),
              child: const SuperResolutionEngineSettings(isReaderCompact: true),
            ),
          ],
          const UpscaleConditionsCard(isReaderCompact: true),
        ],
      );
    }

    if (!presenterReady) return section();
    return ListenableBuilder(
      listenable: presenter,
      builder: (_, _) => section(),
    );
  }
}

/// 当前这本书的身份：本地书用读会话登记的那条路径，在线书用 `插件id:漫画id`。
///
/// **身份只从会话拿**，不写成 `activeLocalBook ?? …`。那个短路写法在
/// 「本地书 A 上再 push 一本在线书 B」时会返回 A 的路径 —— 于是这一颗
/// 读的是 B、写的却是 A 的覆盖：`activeLocalBook` 是全局静态，
/// 而 `LocalReadSession.dispose` 的清理卡在路径比对与 `isLocalComicSource` 之后，
/// 在线书那条路根本不会把它置空。
///
/// 没有登记会话时返回 null，调用方按「跟随全局」处理，而不是编一个键出来。
String? activeReaderBookKey() {
  final coordinator = ReaderSessionCoordinator.instance;
  if (!coordinator.hasActiveSession) return null;
  return RealSrBookScope.keyFor(localPath: coordinator.localSource?.path) ??
      RealSrBookScope.keyFor(
        from: coordinator.from,
        comicId: coordinator.comicId,
      );
}
