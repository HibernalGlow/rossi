import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme.dart';

/// 启动阶段（第一次 `runApp` 之前）失败时的兜底界面。
///
/// 独立最小 `MaterialApp`，不依赖数据库、设置、i18n 或任何业务 Cubit，
/// 保证在 `_initServices` 失败时仍然能把失败阶段、异常和堆栈显示出来。
class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({
    required this.stage,
    required this.error,
    required this.stackTrace,
    super.key,
  });

  /// 失败时正在执行的启动阶段，例如“打开数据库”。
  final String stage;
  final Object error;
  final StackTrace stackTrace;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: toMaterialUiThemeData(
        CalmTheme.build(brightness: Brightness.light),
      ),
      darkTheme: toMaterialUiThemeData(
        CalmTheme.build(brightness: Brightness.dark),
      ),
      // ignore: deprecated_member_use
      home: MaterialUiCompatibilityBridge(
        child: CalmColorsThemeBridge(
          child: _StartupFailureView(
            stage: stage,
            error: error,
            stackTrace: stackTrace,
          ),
        ),
      ),
    );
  }
}

class _StartupFailureView extends StatelessWidget {
  const _StartupFailureView({
    required this.stage,
    required this.error,
    required this.stackTrace,
  });

  final String stage;
  final Object error;
  final StackTrace stackTrace;

  String get _details => '启动失败\n阶段：$stage\n\n错误：$error\n\n堆栈：\n$stackTrace';

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: _details));
    if (!context.mounted) return;
    CalmToast.show(context, title: '已复制启动错误', tone: CalmTone.success);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const CalmEmptyState(
                    icon: Icons.error_outline_rounded,
                    title: 'Breeze',
                  ),
                  const CalmStatusBanner(title: '启动失败', tone: CalmTone.danger),
                  const SizedBox(height: 16),
                  SelectableText(
                    _details,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: m.bodyCompact,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      CalmButton(
                        label: '复制错误',
                        icon: Icons.copy_rounded,
                        variant: CalmButtonVariant.tonal,
                        onPressed: () => _copy(context),
                      ),
                      CalmButton(
                        label: '关闭应用',
                        icon: Icons.power_settings_new_rounded,
                        variant: CalmButtonVariant.primary,
                        onPressed: () => SystemNavigator.pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '该错误已写入日志并上报 Sentry（如果已启用）。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: m.bodyCompact, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
