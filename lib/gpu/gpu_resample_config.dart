import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// GPU 重采样滤波模式（与 Rust `ResampleFilter::filter_mode_u32` 及 Swift Metal 对齐）。
enum GpuResampleFilterMode {
  /// 2-Pass 可分离可变宽 Lanczos3（默认：锐度与抗锯齿兼顾）。
  lanczos3(1),

  /// 无负瓣 2D 面积平均（AreaBox），适合高倍率缩小与注音小字防振铃。
  areaBox(3);

  const GpuResampleFilterMode(this.modeCode);

  final int modeCode;

  static GpuResampleFilterMode fromModeCode(int? code) {
    if (code == areaBox.modeCode) {
      return areaBox;
    }
    return lanczos3;
  }
}

/// 单通道灰阶页（R8Unorm）ICC TRC Gamma 预设。
enum GpuLumaGammaPreset {
  off(0.0, '关闭（直通）'),
  gamma22(2.2, 'Gamma 2.2（标准扫描）'),
  gamma18(1.8, 'Gamma 1.8（旧式日漫）');

  const GpuLumaGammaPreset(this.gamma, this.label);

  final double gamma;
  final String label;

  int get gammaX100 => (gamma * 100).round();

  static GpuLumaGammaPreset fromGammaX100(int? value) {
    switch (value) {
      case 220:
        return gamma22;
      case 180:
        return gamma18;
      default:
        return off;
    }
  }
}

/// GPU 缩放与灰阶渲染配置快照。
@immutable
class GpuResampleConfig {
  const GpuResampleConfig({
    this.filterMode = GpuResampleFilterMode.lanczos3,
    this.linearLightMipmaps = false,
    this.lumaGamma = GpuLumaGammaPreset.off,
  });

  final GpuResampleFilterMode filterMode;
  final bool linearLightMipmaps;
  final GpuLumaGammaPreset lumaGamma;

  int get activeFeatureCount {
    var count = 0;
    if (filterMode == GpuResampleFilterMode.areaBox) count++;
    if (linearLightMipmaps) count++;
    if (lumaGamma != GpuLumaGammaPreset.off) count++;
    return count;
  }

  GpuResampleConfig copyWith({
    GpuResampleFilterMode? filterMode,
    bool? linearLightMipmaps,
    GpuLumaGammaPreset? lumaGamma,
  }) {
    return GpuResampleConfig(
      filterMode: filterMode ?? this.filterMode,
      linearLightMipmaps: linearLightMipmaps ?? this.linearLightMipmaps,
      lumaGamma: lumaGamma ?? this.lumaGamma,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'filterMode': filterMode.modeCode,
    'linearLightMipmaps': linearLightMipmaps,
    'lumaGammaX100': lumaGamma.gammaX100,
  };

  factory GpuResampleConfig.fromJson(Map<String, Object?> map) {
    final rawFilter = map['filterMode'];
    final rawGamma = map['lumaGammaX100'];
    return GpuResampleConfig(
      filterMode: GpuResampleFilterMode.fromModeCode(
        rawFilter is num ? rawFilter.toInt() : null,
      ),
      linearLightMipmaps: map['linearLightMipmaps'] == true,
      lumaGamma: GpuLumaGammaPreset.fromGammaX100(
        rawGamma is num ? rawGamma.toInt() : null,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is GpuResampleConfig &&
        other.filterMode == filterMode &&
        other.linearLightMipmaps == linearLightMipmaps &&
        other.lumaGamma == lumaGamma;
  }

  @override
  int get hashCode => Object.hash(filterMode, linearLightMipmaps, lumaGamma);
}

/// 持久化并向 [GpuPresentController] 广播 GPU 缩放与灰阶配置变更。
class GpuResampleConfigStore extends ChangeNotifier {
  GpuResampleConfigStore._();

  static final GpuResampleConfigStore instance = GpuResampleConfigStore._();

  static const String _prefsKey = 'rossi.reader.gpu_resample_config.v1';

  GpuResampleConfig _config = const GpuResampleConfig();
  bool _loaded = false;
  Future<void>? _loadFuture;

  GpuResampleConfig get config => _config;
  bool get isLoaded => _loaded;

  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, Object?>) {
          final parsed = GpuResampleConfig.fromJson(decoded);
          if (parsed != _config) {
            _config = parsed;
            notifyListeners();
          }
        }
      }
    } catch (_) {
      // 忽略损坏配置，保持安全默认值。
    } finally {
      _loaded = true;
    }
  }

  void update(GpuResampleConfig next) {
    if (next == _config) return;
    _config = next;
    _loaded = true;
    notifyListeners();
    unawaited(_persist(next));
  }

  Future<void> _persist(GpuResampleConfig next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(next.toJson()));
    } catch (_) {
      // 持久化失败不阻断当前会话渲染切换。
    }
  }
}
