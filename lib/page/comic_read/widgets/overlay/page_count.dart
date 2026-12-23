import 'dart:async';
import 'dart:io';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/provider/comic_read_preference_provider.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/ohos/platform.dart';

class PageCountWidget extends ConsumerStatefulWidget {
  final String epPages;
  final int Function()? getCurrentChapterStartSlot;
  final int Function()? getCurrentChapterSlotCount;
  final bool Function(int globalSlot)? isTransitionSlot;
  final String transitionText;

  const PageCountWidget({
    super.key,
    required this.epPages,
    this.getCurrentChapterStartSlot,
    this.getCurrentChapterSlotCount,
    this.isTransitionSlot,
    this.transitionText = '',
  });

  @override
  ConsumerState<PageCountWidget> createState() => _PageCountWidgetState();
}

class _PageCountWidgetState extends ConsumerState<PageCountWidget> {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  ConnectivityResult _connectivityResult = ConnectivityResult.none;
  String _currentTime = '';
  Timer? _timer;
  final Battery _battery = Battery();
  int _batteryLevel = 100;
  BatteryState _batteryState = BatteryState.full;
  StreamSubscription<BatteryState>? _batteryStateSubscription;
  Timer? _ohosStatusTimer;

  @override
  void initState() {
    super.initState();
    if (isOhos) {
      _initOhosStatus();
    } else {
      _initConnectivity();
      _initBattery();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTime();
      _startTimer();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ohosStatusTimer?.cancel();
    _connectivitySubscription?.cancel();
    _batteryStateSubscription?.cancel();
    super.dispose();
  }

  void _initOhosStatus() {
    _refreshOhosStatus();
    _ohosStatusTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _refreshOhosStatus();
    });
  }

  Future<void> _refreshOhosStatus() async {
    try {
      final types = await getOhosConnectivity();
      _updateConnectivityResult(
        types.map(_mapOhosConnectivity).toList(growable: false),
      );
    } catch (_) {}

    try {
      final info = await getOhosBatteryInfo();
      if (info != null && mounted) {
        setState(() {
          _batteryLevel = info.level;
          _batteryState = _mapOhosBatteryState(info.state);
        });
      }
    } catch (_) {}
  }

  ConnectivityResult _mapOhosConnectivity(String type) {
    switch (type) {
      case 'wifi':
        return ConnectivityResult.wifi;
      case 'mobile':
        return ConnectivityResult.mobile;
      case 'ethernet':
        return ConnectivityResult.ethernet;
      case 'bluetooth':
        return ConnectivityResult.bluetooth;
      case 'vpn':
        return ConnectivityResult.vpn;
      case 'none':
        return ConnectivityResult.none;
      default:
        return ConnectivityResult.other;
    }
  }

  BatteryState _mapOhosBatteryState(String state) {
    switch (state) {
      case 'charging':
        return BatteryState.charging;
      case 'full':
        return BatteryState.full;
      case 'discharging':
        return BatteryState.discharging;
      default:
        return BatteryState.unknown;
    }
  }

  void _initBattery() async {
    try {
      final level = await _battery.batteryLevel;
      if (mounted) {
        setState(() => _batteryLevel = level);
      }

      final state = await _battery.batteryState;
      if (mounted) {
        setState(() => _batteryState = state);
      }

      _batteryStateSubscription = _battery.onBatteryStateChanged.listen((
        state,
      ) {
        if (mounted) {
          setState(() => _batteryState = state);
        }
      });
    } catch (_) {}
  }

  IconData getBatteryIcon() {
    if (_batteryState == BatteryState.charging) {
      return Icons.battery_charging_full_rounded;
    }
    if (_batteryLevel >= 95) return Icons.battery_full_rounded;
    if (_batteryLevel >= 80) return Icons.battery_6_bar_rounded;
    if (_batteryLevel >= 60) return Icons.battery_5_bar_rounded;
    if (_batteryLevel >= 50) return Icons.battery_4_bar_rounded;
    if (_batteryLevel >= 30) return Icons.battery_3_bar_rounded;
    if (_batteryLevel >= 20) return Icons.battery_2_bar_rounded;
    if (_batteryLevel >= 10) return Icons.battery_1_bar_rounded;
    return Icons.battery_alert_rounded;
  }

  void _initConnectivity() async {
    try {
      final connectivity = Connectivity();
      final results = await connectivity.checkConnectivity();
      if (results.isNotEmpty) {
        _updateConnectivityResult(results);
      }
      _connectivitySubscription = connectivity.onConnectivityChanged.listen((
        results,
      ) {
        if (mounted && results.isNotEmpty) {
          _updateConnectivityResult(results);
        }
      });
    } catch (_) {}
  }

  void _updateConnectivityResult(List<ConnectivityResult> results) {
    final highestPriority = _getHighestPriorityResult(results);
    if (mounted && highestPriority != _connectivityResult) {
      setState(() {
        _connectivityResult = highestPriority;
      });
    }
  }

  ConnectivityResult _getHighestPriorityResult(
    List<ConnectivityResult> results,
  ) {
    const priorityOrder = [
      ConnectivityResult.wifi,
      ConnectivityResult.mobile,
      ConnectivityResult.satellite,
      ConnectivityResult.none,
      ConnectivityResult.ethernet,
      ConnectivityResult.bluetooth,
      ConnectivityResult.vpn,
      ConnectivityResult.other,
    ];
    for (var type in priorityOrder) {
      if (results.contains(type)) return type;
    }
    return ConnectivityResult.none;
  }

  // 获取网络状态图标
  IconData _getNetworkStatusIcon(ConnectivityResult result) {
    switch (result) {
      case ConnectivityResult.bluetooth:
        return Icons.bluetooth_rounded;
      case ConnectivityResult.wifi:
        return Icons.wifi_rounded;
      case ConnectivityResult.ethernet:
        return Icons.settings_ethernet_rounded;
      case ConnectivityResult.mobile:
        return Icons.signal_cellular_alt_rounded;
      case ConnectivityResult.satellite:
        return Icons.satellite_alt_rounded;
      case ConnectivityResult.none:
        return Icons.wifi_off_rounded;
      case ConnectivityResult.vpn:
        return Icons.vpn_key_rounded;
      case ConnectivityResult.other:
        return Icons.signal_cellular_nodata_rounded;
    }
  }

  void _updateTime() {
    final now = DateTime.now();
    final formattedTime =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    if (formattedTime != _currentTime) {
      setState(() => _currentTime = formattedTime);

      if (!isOhos) {
        _battery.batteryLevel
            .then((level) {
              if (mounted && _batteryLevel != level) {
                setState(() => _batteryLevel = level);
              }
            })
            .catchError((_) {});
      }
    }
  }

  void _startTimer() {
    _scheduleNextMinuteTick();
  }

  void _scheduleNextMinuteTick() {
    _timer?.cancel();
    final now = DateTime.now();
    final msUntilNextMinute =
        (60 - now.second) * 1000 - now.millisecond + 50;
    _timer = Timer(
      Duration(milliseconds: msUntilNextMinute.clamp(250, 60050)),
      () {
        if (!mounted) return;
        _updateTime();
        _scheduleNextMinuteTick();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageIndex = context.select<ReaderCubit, int>(
      (value) => value.state.currentSlot,
    );
    final readSetting = ref.watchEffectiveReadSetting();

    final showPage = readSetting.pageInfoShowPage;
    final showNetwork = readSetting.pageInfoShowNetwork;
    final showBattery = readSetting.pageInfoShowBattery;
    final showTime = readSetting.pageInfoShowTime;
    final opacityPercent = readSetting.pageInfoOpacityPercent.clamp(20, 100);
    final fontSize = readSetting.pageInfoFontSize.clamp(10, 20).toDouble();

    if (!showPage && !showNetwork && !showBattery && !showTime) {
      return const Positioned(top: 0, left: 0, child: SizedBox.shrink());
    }

    final mediaPadding = MediaQuery.paddingOf(context);
    final edge = readSetting.pageInfoEdgePadding.clamp(0, 48).toDouble();
    final sideExtra =
        readSetting.pageInfoHorizontalPosition ==
            ReaderInfoHorizontalPosition.center
        ? 0.0
        : (Platform.isIOS ? 22.0 : 12.0);
    final verticalExtra = Platform.isIOS ? 6.0 : 2.0;
    final showInStatusBar =
        readSetting.pageInfoVerticalPosition ==
            ReaderInfoVerticalPosition.top &&
        readSetting.pageInfoTopInStatusBar;

    final verticalOffset =
        readSetting.pageInfoVerticalPosition == ReaderInfoVerticalPosition.top
        ? (showInStatusBar ? edge : mediaPadding.top + edge + verticalExtra)
        : mediaPadding.bottom + edge + verticalExtra;

    final parsedEpPages = int.tryParse(widget.epPages);
    final totalPageCount = (parsedEpPages != null && parsedEpPages > 0)
        ? parsedEpPages
        : 1;
    final chapterStartSlot = widget.getCurrentChapterStartSlot?.call() ?? 0;
    final chapterSlotCount =
        widget.getCurrentChapterSlotCount?.call() ?? totalPageCount;
    final isTransitionSlot = widget.isTransitionSlot?.call(pageIndex) ?? false;
    final String transitionText = widget.transitionText.isEmpty
        ? t.reader.chapterTransition
        : widget.transitionText;
    final String pageText;
    if (isTransitionSlot) {
      pageText = transitionText;
    } else {
      final localSlotIndex = (pageIndex - chapterStartSlot).clamp(
        0,
        chapterSlotCount > 0 ? chapterSlotCount - 1 : 0,
      );
      final currentDisplayPage = getDisplayPageNumber(
        slotIndex: localSlotIndex,
        enableDoublePage: readSetting.doublePageMode,
        insertLeadingBlank:
            readSetting.doublePageMode && readSetting.doublePageLeadingBlank,
      ).clamp(1, totalPageCount);
      pageText = '$currentDisplayPage/$totalPageCount';
    }

    final panel = _PageInfoPanel(
      pageText: pageText,
      showPage: showPage,
      showNetwork: showNetwork,
      showBattery: showBattery,
      showTime: showTime,
      currentTime: _currentTime,
      batteryLevel: _batteryLevel,
      networkIcon: _getNetworkStatusIcon(_connectivityResult),
      batteryIcon: getBatteryIcon(),
      opacityPercent: opacityPercent,
      fontSize: fontSize,
    );

    final isTop =
        readSetting.pageInfoVerticalPosition == ReaderInfoVerticalPosition.top;
    final horizontalPosition = readSetting.pageInfoHorizontalPosition;

    if (horizontalPosition == ReaderInfoHorizontalPosition.center) {
      return Positioned(
        top: isTop ? verticalOffset : null,
        bottom: isTop ? null : verticalOffset,
        left: 0,
        right: 0,
        child: Align(
          alignment: isTop ? Alignment.topCenter : Alignment.bottomCenter,
          child: panel,
        ),
      );
    }

    final left = horizontalPosition == ReaderInfoHorizontalPosition.left
        ? mediaPadding.left + edge + sideExtra
        : null;
    final right = horizontalPosition == ReaderInfoHorizontalPosition.right
        ? mediaPadding.right + edge + sideExtra
        : null;

    return Positioned(
      top: isTop ? verticalOffset : null,
      bottom: isTop ? null : verticalOffset,
      left: left,
      right: right,
      child: panel,
    );
  }
}

class _PageInfoPanel extends StatelessWidget {
  final String pageText;
  final bool showPage;
  final bool showNetwork;
  final bool showBattery;
  final bool showTime;
  final String currentTime;
  final int batteryLevel;
  final IconData networkIcon;
  final IconData batteryIcon;
  final int opacityPercent;
  final double fontSize;

  const _PageInfoPanel({
    required this.pageText,
    required this.showPage,
    required this.showNetwork,
    required this.showBattery,
    required this.showTime,
    required this.currentTime,
    required this.batteryLevel,
    required this.networkIcon,
    required this.batteryIcon,
    required this.opacityPercent,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final alpha = (opacityPercent / 100).clamp(0.2, 1.0);
    final radius = BorderRadius.circular(10);
    final capsuleColor = c.surface.withValues(alpha: alpha);
    final ink = c.text;
    final mutedInk = ink.withValues(alpha: 0.74);
    final borderColor = ink.withValues(alpha: 0.14 * alpha);
    final shadows = [
      for (final s in c.shadowSm)
        s.copyWith(color: s.color.withValues(alpha: s.color.a * alpha)),
    ];

    final textStyle = TextStyle(
      color: ink,
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      height: 1.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final iconSize = (fontSize + 1).clamp(10.0, 24.0);

    final items = <Widget>[];
    if (showPage) {
      items.add(Text(pageText, style: textStyle));
    }
    if (showNetwork) {
      items.add(
        VenireAutoGlyphIcon.fromIconData(
          networkIcon,
          color: mutedInk,
          size: iconSize,
        ),
      );
    }
    if (showBattery) {
      items.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            VenireAutoGlyphIcon.fromIconData(
              batteryIcon,
              color: mutedInk,
              size: iconSize,
            ),
            const SizedBox(width: 3),
            Text('$batteryLevel%', style: textStyle),
          ],
        ),
      );
    }
    if (showTime) {
      items.add(Text(currentTime, style: textStyle));
    }

    final capsule = DecoratedBox(
      decoration: BoxDecoration(
        color: capsuleColor,
        borderRadius: radius,
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < items.length; i++) ...[
              items[i],
              if (i != items.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );

    // 避免在活跃漫画画布上方常驻 BackdropFilter（每帧滚动均触发背景回读与模糊）。
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: shadows),
      child: capsule,
    );
  }
}
