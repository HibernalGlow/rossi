/// Web 上的主窗口占位实现。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 浏览器没有系统窗口，`window_manager` 在 Web 也没有实现，因此恒返回 null，
/// 调用方（标题栏、托盘、窗口逻辑）在 Web 分支本来就不会被启用。
library;

import 'package:window_manager/window_manager.dart';

/// Web 上不存在可操作的桌面窗口。
Window? get mainWindow => null;
