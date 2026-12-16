import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/platform/desktop/desktop_window.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:venire_assets/venire_assets.dart';

/// 桌面自定义标题栏（仅桌面平台使用）：
/// - 支持 Rossi [transparent] 浮层透明模式与 `appDisplayName`；
/// - 自动适配默认 MD3 Expressive 与可选 CalmUI 原版底色/边框。
class CustomTitleBar extends StatefulWidget {
  const CustomTitleBar({super.key, this.transparent = false});

  /// 不画底色（浮在内容上的那一档）。
  final bool transparent;

  @override
  State<CustomTitleBar> createState() => _CustomTitleBarState();
}

class _CustomTitleBarState extends State<CustomTitleBar> {
  bool _isMaximized = false;
  ListenerId? _windowListenerId;

  @override
  void initState() {
    super.initState();
    _windowListenerId = mainWindow?.addListener(_handleWindowEvent);
    _isMaximized = mainWindow?.isMaximized ?? false;
  }

  @override
  void dispose() {
    final listenerId = _windowListenerId;
    if (listenerId != null) {
      mainWindow?.removeListener(listenerId);
      _windowListenerId = null;
    }
    super.dispose();
  }

  void _handleWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowMaximizedEvent():
      case WindowRestoredEvent():
        final maximized = mainWindow?.isMaximized ?? false;
        if (mounted && maximized != _isMaximized) {
          setState(() => _isMaximized = maximized);
        }
      case _:
        break;
    }
  }

  void _minimize() => mainWindow?.minimize();

  void _toggleMaximize() {
    final window = mainWindow;
    if (window == null) return;
    if (window.isMaximized) {
      window.unmaximize();
    } else {
      window.maximize();
    }
  }

  void _handleClose() {
    mainWindow?.close();
  }

  @override
  Widget build(BuildContext context) {
    final isCalm = ExpressiveThemeController.instance.isCalmTheme;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final c = context.calm;
    final isMacOS = Platform.isMacOS;
    final titleColor = isCalm
        ? (isMacOS ? c.text2 : c.text)
        : (isMacOS
              ? colorScheme.onSurface.withValues(alpha: 0.7)
              : colorScheme.onSurface);

    return Container(
      height: 40,
      color: widget.transparent || !isCalm
          ? (widget.transparent ? Colors.transparent : colorScheme.surface)
          : null,
      decoration: !widget.transparent && isCalm
          ? BoxDecoration(
              color: c.bg,
              border: Border(bottom: BorderSide(color: c.border)),
            )
          : null,
      child: Row(
        children: [
          if (isMacOS) const SizedBox(width: 80),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => mainWindow?.startDragging(),
              onDoubleTap: _toggleMaximize,
              child: Row(
                children: [
                  if (!isMacOS) ...[
                    const SizedBox(width: 12),
                    // 应用内图标跟随设置实时切换（macOS 走系统原生标题栏，不需要这一枚）。
                    ListenableBuilder(
                      listenable: AppIconController.instance,
                      builder: (context, _) {
                        final expressive =
                            AppIconController.instance.effectiveInternalIcon ==
                            RossiAppIconStyle.expressive;
                        return Image.asset(
                          expressive
                              ? VenireAssets.appIconIcoExpressive
                              : VenireAssets.appIconIco,
                          width: 18,
                          height: 18,
                          fit: BoxFit.contain,
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    Text(
                      appDisplayName,
                      textHeightBehavior: kCalmTextHeightBehavior,
                      strutStyle: calmStrut(12.5),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: titleColor,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  ],
                  if (isMacOS) const Spacer(),
                  if (isMacOS)
                    Text(
                      appDisplayName,
                      textHeightBehavior: kCalmTextHeightBehavior,
                      strutStyle: calmStrut(12.5),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: titleColor,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  if (isMacOS) const Spacer(),
                ],
              ),
            ),
          ),
          if (!isMacOS) ...[
            _TitleBarButton(
              icon: AppGlyphs.windowMinimize,
              onPressed: _minimize,
              hoverColor: c.surfaceHover,
              iconColor: c.text2,
            ),
            _TitleBarButton(
              icon: _isMaximized
                  ? AppGlyphs.windowRestore
                  : AppGlyphs.windowMaximize,
              onPressed: _toggleMaximize,
              hoverColor: c.surfaceHover,
              iconColor: c.text2,
            ),
            _TitleBarButton(
              icon: AppGlyphs.close,
              onPressed: _handleClose,
              hoverColor: c.danger,
              hoverIconColor: Colors.white,
              iconColor: c.text2,
            ),
          ],
        ],
      ),
    );
  }
}

/// 标题栏上的单个按钮
class _TitleBarButton extends StatefulWidget {
  final Glyph icon;
  final VoidCallback onPressed;
  final Color hoverColor;
  final Color iconColor;
  final Color? hoverIconColor;

  const _TitleBarButton({
    required this.icon,
    required this.onPressed,
    required this.hoverColor,
    required this.iconColor,
    this.hoverIconColor,
  });

  @override
  State<_TitleBarButton> createState() => _TitleBarButtonState();
}

class _TitleBarButtonState extends State<_TitleBarButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          width: 46,
          height: 40,
          color: _isHovered ? widget.hoverColor : Colors.transparent,
          alignment: Alignment.center,
          child: GlyphIcon(
            widget.icon,
            size: 18,
            color: _isHovered
                ? (widget.hoverIconColor ?? widget.iconColor)
                : widget.iconColor,
          ),
        ),
      ),
    );
  }
}
