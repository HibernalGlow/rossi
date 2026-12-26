import 'package:flutter/foundation.dart';

/// 阅读会话级临时「允许强制超分」开关。
///
/// 仅驻留内存，绝不写入 SharedPreferences：
/// - 在当前阅读会话内跨页保持生效；
/// - 开启后无视分辨率阈值、条件超分跳过、1.1× 显示增益门控与 48 MP 像素上限；
/// - 退出阅读会话时由会话清理钩子自动复位为关闭。
class RealSrForceUpscale extends ChangeNotifier {
  RealSrForceUpscale._();

  static final RealSrForceUpscale instance = RealSrForceUpscale._();

  bool _enabled = false;

  bool get enabled => _enabled;

  void setEnabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
  }

  void toggle() => setEnabled(!_enabled);

  void reset() => setEnabled(false);
}
