import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_state.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/reader/online_translated_page_surface.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';

/// 「翻到新的一页自动译」那条开关的执行端。
///
/// 同时支持：
/// - 本地漫画（`LocalReadSession` + GPU 增强图轨）；
/// - 在线漫画（Rossi 插件源与 Ptilo 外部画廊，走 `OnlineTranslatedPageTrack` + `OnlineTranslatedPageSurface`）。
class ReaderAutoTranslatePage extends StatefulWidget {
  const ReaderAutoTranslatePage({super.key, required this.child});

  final Widget child;

  @override
  State<ReaderAutoTranslatePage> createState() =>
      _ReaderAutoTranslatePageState();
}

/// 自动档那一格该不该动手 —— 纯函数，为了能被直接量。
bool readerAutoTranslateShouldRun({
  required bool auto,
  required bool supported,
  required bool running,
  required bool owned,
  required bool building,
  required bool alreadyTried,
  required int index,
}) {
  return auto &&
      supported &&
      !running &&
      !owned &&
      !building &&
      !alreadyTried &&
      index >= 0;
}

class _ReaderAutoTranslatePageState extends State<ReaderAutoTranslatePage> {
  static final OnlineTranslatedPageSurface _onlineSurface =
      OnlineTranslatedPageSurface();
  static final OnlineTranslatedPageInput _onlineInput =
      OnlineTranslatedPageInput();

  bool _auto = OcrSettings.defaultAutoTranslatePage;

  /// 已经为哪一页尝试过。同一页只试一次：失败不重试，否则每帧重建都会
  /// 重新发起一次十几秒的推理。翻页、换章或重开开关时清掉。
  int _lastTriedIndex = -1;
  String? _lastOnlineScope;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    OcrSettings.changes.addListener(_onSettingsChanged);
    OnlineTranslatedPageTrack.instance.addListener(_onOnlineTrackChanged);
    unawaited(_loadSetting());
  }

  @override
  void dispose() {
    OcrSettings.changes.removeListener(_onSettingsChanged);
    OnlineTranslatedPageTrack.instance.removeListener(_onOnlineTrackChanged);
    super.dispose();
  }

  Future<void> _loadSetting() async {
    final value = await OcrSettings.loadAutoTranslatePage();
    if (!mounted) return;
    final wasOff = !_auto;
    setState(() => _auto = value);
    if (wasOff && value) {
      // 刚打开：当前这一页就补一次，不用等用户翻一页才见效。
      _lastTriedIndex = -1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _runForCurrentPage());
    }
    if (!value) _lastTriedIndex = -1;
  }

  void _onSettingsChanged() => unawaited(_loadSetting());

  void _onOnlineTrackChanged() {
    if (!mounted || !_auto) return;
    final scope = OnlineTranslatedPageTrack.instance.scope;
    if (scope != _lastOnlineScope) {
      _lastOnlineScope = scope;
      _lastTriedIndex = -1;
    }
    if (scope != null && LocalReadSession.instance.currentSource == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runForCurrentPage());
    }
  }

  void _runForCurrentPage() {
    if (!mounted) return;
    _run(context.read<ReaderCubit>().state.currentSlot);
  }

  Future<void> _run(int index) async {
    final controller = TranslatedPageController.instance;
    if (!readerAutoTranslateShouldRun(
      auto: _auto,
      supported: ocrSupportedHere,
      running: _running,
      owned: controller.isOwned(index) || controller.isOverlayActive(index),
      building: controller.phase == TranslatedPagePhase.building,
      alreadyTried: index == _lastTriedIndex,
      index: index,
    )) {
      return;
    }
    final localSource = LocalReadSession.instance.currentSource;
    final localPresenter = LocalReadSession.instance.presenter;
    final PageSource source;
    final TranslatedPagePresenter presenter;
    if (localSource != null && localPresenter != null) {
      source = localSource;
      presenter = TranslatedPagePresenter.of(localPresenter);
    } else if (OnlineTranslatedPageTrack.instance.hasScope) {
      source = _onlineInput;
      presenter = _onlineSurface;
    } else {
      return;
    }

    _lastTriedIndex = index;
    _running = true;
    try {
      final ok = await controller.toggle(
        source: source,
        presenter: presenter,
        index: index,
      );
      // 当前页翻译就绪后，自动按单通道串行预热后 2 页（+1 -> +2），翻到下一页直接秒出。
      if (ok && mounted && _auto && source.pageCount > 1) {
        unawaited(
          controller.schedulePrefetch(
            source: source,
            currentIndex: index,
            lookahead: 2,
          ),
        );
      }
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ReaderCubit, ReaderState>(
      listenWhen: (previous, current) =>
          previous.currentSlot != current.currentSlot,
      listener: (context, state) => _run(state.currentSlot),
      child: widget.child,
    );
  }
}
