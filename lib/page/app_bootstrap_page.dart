import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart' as app_router;
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/migration/compatible.dart';
import 'package:zephyr/plugin/bridge/dart_tools_bridge.dart';
import 'package:zephyr/plugin/plugin_cloud_update_service.dart';
import 'package:zephyr/plugin/plugin_registry_service.dart';
import 'package:zephyr/service/lifecycle/foreground_task/foreground_task_service.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/gesture_lock.dart';
import 'package:zephyr/widgets/toast.dart';

@RoutePage()
class AppBootstrapPage extends StatelessWidget {
  const AppBootstrapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StringSelectCubit()..setDate(t.appBootstrap.initializing),
      child: const AppBootstrapView(),
    );
  }
}

class AppBootstrapView extends StatefulWidget {
  const AppBootstrapView({super.key});

  @override
  State<AppBootstrapView> createState() => _AppBootstrapViewState();
}

class _AppBootstrapViewState extends State<AppBootstrapView> {
  String _stage = t.appBootstrap.initializing;
  Object? _error;
  StackTrace? _stackTrace;
  bool _showSlowDiagnostics = false;
  Timer? _slowTimer;
  int _attemptId = 0;

  @override
  void initState() {
    super.initState();
    _startBootstrap();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  void _startBootstrap() {
    _slowTimer?.cancel();
    final attempt = ++_attemptId;
    if (mounted) {
      setState(() {
        _stage = t.appBootstrap.initializing;
        _error = null;
        _stackTrace = null;
        _showSlowDiagnostics = false;
      });
    }
    _slowTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted || attempt != _attemptId || _error != null) return;
      setState(() => _showSlowDiagnostics = true);
    });
    unawaited(_goNext(attempt));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    if (_error != null) {
      final details =
          '${t.common.appStartupFailed}\n${t.common.startupStage(stage: _stage)}\n\n$_error\n\n${_stackTrace ?? ''}';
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
                    CalmStatusBanner(
                      title: t.common.appStartupFailed,
                      tone: CalmTone.danger,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      t.common.startupStage(stage: _stage),
                      style: TextStyle(color: c.text2, fontSize: m.bodyCompact),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      '$_error\n\n${_stackTrace ?? ''}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: m.bodyCompact,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        CalmButton(
                          label: t.common.retry,
                          variant: CalmButtonVariant.primary,
                          onPressed: _startBootstrap,
                        ),
                        CalmButton(
                          label: t.common.copy,
                          variant: CalmButtonVariant.tonal,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: details));
                            showSuccessToast(t.common.copy);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BlocBuilder<StringSelectCubit, String>(
                  builder: (context, state) {
                    return CalmLoading(label: state, size: 22);
                  },
                ),
                if (_showSlowDiagnostics) ...[
                  const SizedBox(height: 16),
                  Text(
                    t.common.startupStage(stage: _stage),
                    style: TextStyle(color: c.text2, fontSize: m.bodyCompact),
                  ),
                  const SizedBox(height: 12),
                  CalmButton(
                    label: t.common.retry,
                    variant: CalmButtonVariant.tonal,
                    onPressed: _startBootstrap,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _goNext(int attempt) async {
    void updateStatus(String msg) {
      if (mounted && attempt == _attemptId) {
        context.read<StringSelectCubit>().setDate(msg);
      }
    }

    try {
      final stopwatch = Stopwatch()..start();

      _stage = 'registerDartTools';
      registerDartTools();

      _stage = 'ForegroundTaskService.listenEvents';
      try {
        ForegroundTaskService.instance.listenEvents();
      } catch (e, st) {
        logger.w('前台任务事件监听失败（非致命）', error: e, stackTrace: st);
      }

      _stage = 'ensureCompatibleMigration';
      if (mounted) await ensureCompatibleMigration(context);
      if (!mounted || attempt != _attemptId) return;

      updateStatus(t.appBootstrap.initializing);
      _stage = 'PluginRegistryService.init';
      // 注册表本身只是从 ObjectBox 读取本地状态，保留在首屏前完成；插件的
      // QuickJS runtime 与 getInfo 可能触发较慢的初始化/网络请求，放到后台，
      // 主页先用持久化的 getInfo 缓存绘制，避免每次启动都卡在加载页。
      await PluginRegistryService.I.init();
      unawaited(() async {
        try {
          await PluginRegistryService.I.loadMissingPluginInfos();
        } catch (e, stackTrace) {
          logger.w('插件信息后台预热失败', error: e, stackTrace: stackTrace);
        }
      }());
      PluginCloudUpdateService.I.scheduleSilentCloudUpdate(
        delay: const Duration(minutes: 1),
      );

      // 不再人为停留 200ms。加载页已经提供了明确反馈，初始化完成后立即进入主页。
      stopwatch.stop();

      if (!mounted || attempt != _attemptId) return;

      final globalSettingCubit = context.read<GlobalSettingCubit>();
      final globalSetting = globalSettingCubit.state;
      final appLockSetting = globalSetting.appLockSetting;
      if (appLockSetting.enabled && appLockSetting.isReady) {
        _stage = 'appLock';
        updateStatus(t.appBootstrap.verifyGesture);
        final unlockResult = await showGestureUnlockDialog(
          context,
          expectedHash: appLockSetting.gesturePasswordHash,
          title: t.gestureLock.appLocked,
          hint: t.gestureLock.verifyToUnlock,
          showForgotPassword: true,
        );
        if (!mounted || attempt != _attemptId) {
          return;
        }
        if (unlockResult == GestureUnlockResult.forgotPassword) {
          final verified = await showPinVerifyDialog(
            context,
            expectedHash: appLockSetting.resetPinHash,
            title: t.gestureLock.resetGesturePassword,
            hint: t.gestureLock.resetPinHint,
          );
          if (!mounted || attempt != _attemptId) {
            return;
          }
          if (verified == true) {
            globalSettingCubit.updateState(
              (current) =>
                  current.copyWith(appLockSetting: const AppLockSettingState()),
            );
            showSuccessToast(t.gestureLock.passwordCleared);
            updateStatus(t.gestureLock.passwordCleared);
            _slowTimer?.cancel();
            context.router.replace(const app_router.NavigationBar());
            return;
          }
          _slowTimer?.cancel();
          updateStatus(t.appBootstrap.pinVerifyFailed);
          return;
        }
        if (unlockResult != GestureUnlockResult.success) {
          _slowTimer?.cancel();
          updateStatus(t.appBootstrap.unlockCancelled);
          return;
        }
        updateStatus(t.appBootstrap.enteringApp);
      }

      _stage = 'router.replace(NavigationBar)';
      _slowTimer?.cancel();
      await context.router.replace(const app_router.NavigationBar());
    } catch (error, stackTrace) {
      _slowTimer?.cancel();
      logger.e(
        'AppBootstrap failed at $_stage',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted || attempt != _attemptId) return;
      setState(() {
        _error = error;
        _stackTrace = stackTrace;
      });
    }
  }
}
