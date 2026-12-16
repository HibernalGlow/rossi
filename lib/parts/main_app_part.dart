part of '../main.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.embeddedInVenire = false});

  /// 为 true 时嵌入 Venire 统一宿主壳：不重复接管外层桌面标题栏与托盘退出拦截。
  final bool embeddedInVenire;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  /// 主窗口事件监听句柄，dispose 时注销。
  ListenerId? _windowListenerId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!widget.embeddedInVenire) {
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        _attachWindowEvents();
        WindowLogic.initWindow();
      }
      initSystemTray(
        onShowWindow: showMainWindow,
        onExitApp: _performGracefulExit,
      );
      // 系统图标在设置里切换后，托盘图标要跟着换。
      AppIconController.instance.onSystemIconChanged = updateSystemTrayIcon;
    }

    if (Platform.isLinux) {
      _linuxWindowChannel.setMethodCallHandler((call) async {
        if (call.method == 'windowCloseRequested') {
          _handleCloseRequest();
        }
      });
    }

    // 启动命名管道监听，用于接收外部退出信号（仅 Windows）
    if (Platform.isWindows) {
      rust_system.startShutdownListener().listen((shouldExit) {
        if (shouldExit) {
          _performGracefulExit();
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!widget.embeddedInVenire &&
        (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      final listenerId = _windowListenerId;
      if (listenerId != null) {
        mainWindow?.removeListener(listenerId);
        _windowListenerId = null;
      }
      disposeSystemTray();
      AppIconController.instance.onSystemIconChanged = null;
    }
    super.dispose();
  }

  /// 注册主窗口事件监听（窗口尚未创建时下一帧重试一次）。
  void _attachWindowEvents() {
    if (_windowListenerId != null) return;
    final window = mainWindow;
    if (window == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _windowListenerId != null) return;
        final retryWindow = mainWindow;
        if (retryWindow == null) {
          logger.w('主窗口事件监听注册失败：窗口尚未就绪');
          return;
        }
        _windowListenerId = retryWindow.addListener(_handleWindowEvent);
      });
      return;
    }
    _windowListenerId = window.addListener(_handleWindowEvent);
  }

  void _handleWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowResizedEvent():
      case WindowMovedEvent():
        WindowLogic.saveWindowState();
      // 最大化/还原（含从最小化恢复）都会影响保存的尺寸，立即落盘。
      case WindowMaximizedEvent():
      case WindowRestoredEvent():
        WindowLogic.saveWindowStateImmediately();
      case WindowFocusedEvent():
        if (mounted) setState(() {});
      // 关闭请求一律先拦下，由 _handleCloseRequest 决定隐藏还是退出。
      case WindowCloseRequestedEvent(:final request):
        request.cancel();
        _handleCloseRequest();
      // ignore: unreachable_switch_case
      case _:
        break;
    }
  }

  /// 应用级退出请求不一定经过窗口关闭回调，退出前补存一次窗口状态。
  @override
  Future<AppExitResponse> didRequestAppExit() async {
    if (!widget.embeddedInVenire &&
        (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      await WindowLogic.saveWindowStateImmediately();
    }
    return AppExitResponse.exit;
  }

  /// 立即隐藏窗口再退出，让用户感知不到 Dart VM 清理的延迟
  Future<void> _forceExit() async {
    await WindowLogic.saveWindowStateImmediately();
    // 先隐藏窗口（同步 FFI 调用，零延迟），再强杀进程，
    // 让用户感知不到 Dart VM 回收的延迟。
    mainWindow?.hide();
    await database.close();
    nuclearKillProcess();
  }

  bool _handlingCloseRequest = false;

  static const MethodChannel _linuxWindowChannel = MethodChannel(
    'breeze/linux/window',
  );

  Future<void> _handleCloseRequest() async {
    if (_handlingCloseRequest) return;
    _handlingCloseRequest = true;
    try {
      final closeBehavior = await WindowLogic.loadCloseBehavior();
      switch (closeBehavior) {
        case DesktopCloseBehavior.hide:
          await _hideWindow();
          return;
        case DesktopCloseBehavior.close:
          await _forceExit();
          return;
        case DesktopCloseBehavior.ask:
          break;
      }

      if (Platform.isLinux) {
        mainWindow?.show();
      }
      final dialogContext = appRouter.navigatorKey.currentContext;
      if (dialogContext == null || !dialogContext.mounted) {
        await _forceExit();
        return;
      }
      var rememberChoice = false;
      final choice = await showCalmDialog<_CloseConfirmAction>(
        dialogContext,
        title: '提示',
        subtitle: '隐藏到托盘或关闭程序',
        icon: Icons.power_settings_new_rounded,
        tone: CalmTone.warning,
        bodyBuilder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => CalmCheckboxTile(
            label: '记住我的选择',
            value: rememberChoice,
            onChanged: (value) => setDialogState(() => rememberChoice = value),
          ),
        ),
        actionsBuilder: (ctx) => [
          CalmButton(
            label: '取消',
            variant: CalmButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          CalmButton(
            label: '隐藏',
            variant: CalmButtonVariant.tonal,
            onPressed: () => Navigator.of(ctx).pop(_CloseConfirmAction.hide),
          ),
          CalmButton(
            label: '关闭',
            variant: CalmButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(_CloseConfirmAction.close),
          ),
        ],
      );
      switch (choice) {
        case _CloseConfirmAction.hide:
          if (rememberChoice) {
            await WindowLogic.saveCloseBehavior(DesktopCloseBehavior.hide);
          }
          await _hideWindow();
        case _CloseConfirmAction.close:
          if (rememberChoice) {
            await WindowLogic.saveCloseBehavior(DesktopCloseBehavior.close);
          }
          await _forceExit();
        case null:
          break;
      }
    } finally {
      _handlingCloseRequest = false;
    }
  }

  /// 隐藏窗口到任务栏托盘，不退出程序
  Future<void> _hideWindow() async {
    await WindowLogic.saveWindowStateImmediately();
    mainWindow?.hide();
  }

  Future<void> _performGracefulExit() async {
    await _forceExit();
  }

  @override
  Widget build(BuildContext context) {
    return TranslationProvider(
      child: AnimatedBuilder(
        animation: Listenable.merge([
          FontProfileController.instance,
          ExpressiveThemeController.instance,
        ]),
        builder: (context, _) {
          final globalSettingState = context.watch<GlobalSettingCubit>().state;

          final host = widget.embeddedInVenire
              ? VenireColorScope.maybeOf(context)
              : null;
          final bridge = widget.embeddedInVenire
              ? VenireWorkspaceScope.maybeOf(context)
              : null;
          final hostPackId = bridge?.themePackId;
          final effectiveUiStyle =
              widget.embeddedInVenire && hostPackId != null
              ? (hostPackId == 'venire_energy' &&
                        !ExpressiveThemeController.instance.isCalmTheme
                    ? AppUiThemeStyle.energy
                    : (hostPackId == 'material_3_expressive' &&
                              ExpressiveThemeController.instance.isEnergyTheme
                          ? AppUiThemeStyle.expressive
                          : ExpressiveThemeController.instance.uiThemeStyle))
              : ExpressiveThemeController.instance.uiThemeStyle;
          return VenireSystemColorsBuilder(
            enabled: host == null && !isOhos,
            builder: (systemColors) {
              final colors =
                  host?.colors ??
                  (globalSettingState.dynamicColor ? systemColors : null);
              final lightSeed =
                  colors?.light.primary ?? globalSettingState.seedColor;
              final darkSeed =
                  colors?.dark.primary ?? globalSettingState.seedColor;
              var lightColorScheme = colors == null
                  ? expressiveColorSchemeFromSeed(
                      seedColor: lightSeed,
                      brightness: Brightness.light,
                    )
                  : toMaterialUiColorScheme(colors.light);
              var darkColorScheme = colors == null
                  ? expressiveColorSchemeFromSeed(
                      seedColor: darkSeed,
                      brightness: Brightness.dark,
                    )
                  : toMaterialUiColorScheme(colors.dark);
              final tweakcn =
                  host == null && globalSettingState.tweakcnThemeEnabled
                  ? TweakcnThemeLibrary.decode(
                      globalSettingState.tweakcnThemeJson,
                    ).activeTheme
                  : null;
              if (tweakcn != null) {
                lightColorScheme = tweakcn.apply(
                  lightColorScheme,
                  Brightness.light,
                );
                darkColorScheme = tweakcn.apply(
                  darkColorScheme,
                  Brightness.dark,
                );
              }
              final themeShapeRadius = tweakcn?.radius ?? kDefaultPanelRadius;

              final isLinuxDesktop = !kIsWeb && Platform.isLinux;
              const linuxFontFamily = 'Noto Sans CJK SC';
              const linuxFontFamilyFallback = <String>[
                'WenQuanYi Micro Hei',
                'Droid Sans Fallback',
              ];

              TextTheme withConfiguredFonts(TextTheme base) {
                var themed = base;
                if (isLinuxDesktop) {
                  themed = themed.apply(
                    fontFamily: linuxFontFamily,
                    fontFamilyFallback: linuxFontFamilyFallback,
                  );
                }
                return FontProfileController.instance.applyToTextTheme(themed);
              }

              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                routerConfig: appRouter.config(
                  // 深层跳转 / 跨层退栈时吊销封面返程飞行，避免飞回已失效的位置。
                  navigatorObservers: () => [
                    AutoRouteObserver(),
                    ComicCoverFlightObserver(),
                  ],
                ),
                scrollBehavior: AppScrollBehavior(
                  showScrollbar: globalSettingState.effectiveShowScrollbar,
                  alwaysVisible: globalSettingState.alwaysShowScrollbar,
                ),
                builder: (context, child) {
                  Widget content = Actions(
                    actions: <Type, Action<Intent>>{
                      EscapeIntent: CallbackAction<EscapeIntent>(
                        onInvoke: (intent) {
                          // 先让当前焦点失焦，避免 pop 时 InputDecorator 才第一次变 dirty；
                          // 再把 pop 推迟到下一帧，让失焦引发的重建在当前帧完成。
                          FocusManager.instance.primaryFocus?.unfocus();
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            appRouter.maybePop();
                          });
                          return null;
                        },
                      ),
                    },
                    child: Shortcuts(
                      shortcuts: <ShortcutActivator, Intent>{
                        const SingleActivator(LogicalKeyboardKey.escape):
                            const EscapeIntent(),
                      },
                      child: Focus(autofocus: true, child: child!),
                    ),
                  );

                  content = Listener(
                    onPointerDown: (PointerDownEvent event) {
                      // 弹出层的托盘要有「从哪儿长出来」的原点，而没有触发钮
                      // 的调用点（右键菜单项、长按、服务层）手边一个矩形也没有
                      // —— 那时退回这里。见 `PopupPointerOrigin`。
                      PopupPointerOrigin.record(event.position);
                      if (event.buttons & kBackMouseButton != 0) {
                        appRouter.maybePop();
                      }
                    },
                    child: content,
                  );

                  if (!widget.embeddedInVenire &&
                      (Platform.isWindows ||
                          Platform.isLinux ||
                          Platform.isMacOS)) {
                    // 自制标题栏 + 内容。窗口全屏时标题栏整条让位 ——
                    // 判据是窗口自己的全屏事件，见 DesktopShellFrame。
                    // 透明开关打开后摆放再分两档：独立行（默认）/ 融合浮层。
                    content = DesktopShellFrame(
                      transparentTitleBar:
                          globalSettingState.transparentDesktopTitleBar,
                      titleBarFused:
                          globalSettingState.transparentTitleBarFused,
                      child: content,
                    );
                  } else if (widget.embeddedInVenire) {
                    final chrome = VenireWindowChromeScope.maybeOf(context);
                    final topInset = chrome?.topInset ?? 0.0;
                    if (topInset > 0) {
                      // 嵌入 Venire 且宿主开启透明/内嵌标题栏时，为所有 Rossi 页面
                      // （含推入的子路由与阅读器）在顶部叠加透传拖拽区，修复拖不动问题。
                      content = Stack(
                        children: [
                          Positioned.fill(child: content),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: topInset,
                            child: VenireTitleBarDragArea(
                              doubleTapEnabled: false,
                              child: SizedBox.expand(),
                            ),
                          ),
                        ],
                      );
                    }
                  }
                  final effectiveMotionLevel =
                      globalSettingState
                          .eInkSetting
                          .shouldRemoveRouteTransition
                      ? MotionLevel.off
                      : globalSettingState.motionLevel;
                  final effectiveMotionTier =
                      (widget.embeddedInVenire
                          ? VenireMotionScope.maybeOf(context)
                          : null) ??
                      toVenireMotionTier(effectiveMotionLevel);
                  // 第三方依赖仍有 legacy Material widget，需要这个桥接层提供旧主题
                  // 与本地化上下文；待依赖迁移后可移除。
                  // ignore: deprecated_member_use
                  return MaterialUiCompatibilityBridge(
                    // 动效等级与主题形状放在最外层：同步挂载 VenireMotionScope 与 MotionLevelScope。
                    child: CalmColorsThemeBridge(
                      isAMOLED: host == null && globalSettingState.isAMOLED,
                      child: VenireMotionScope(
                        tier: effectiveMotionTier,
                        child: MotionLevelScope(
                          level: fromVenireMotionTier(effectiveMotionTier),
                          child: ThemeShapeScope(
                            radius: themeShapeRadius,
                            style: globalSettingState.expressiveShapeStyle,
                            child: AppIdentityMigrationNotice(child: content),
                          ),
                        ),
                      ),
                    ),
                  );
                },
                locale: TranslationProvider.of(context).flutterLocale,
                title: appDisplayName,
                themeMode: switch (host?.themeMode) {
                  flutter.ThemeMode.dark => ThemeMode.dark,
                  flutter.ThemeMode.light => ThemeMode.light,
                  flutter.ThemeMode.system => ThemeMode.system,
                  null =>
                    widget.embeddedInVenire &&
                            VenireWorkspaceScope.maybeOf(context) != null
                        ? (VenireWorkspaceScope.maybeOf(context)!.isDarkMode
                              ? ThemeMode.dark
                              : ThemeMode.light)
                        : globalSettingState.themeMode,
                },
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: buildAppThemeData(
                  expressiveColorScheme: lightColorScheme,
                  calmSeedColor: lightSeed,
                  textThemeTransform: withConfiguredFonts,
                  eInkEnabled: globalSettingState.eInkSetting.enabled,
                  uiThemeStyle: effectiveUiStyle,
                  useResolvedColorScheme: host != null,
                ),
                darkTheme: buildAppThemeData(
                  expressiveColorScheme: darkColorScheme,
                  calmSeedColor: darkSeed,
                  textThemeTransform: withConfiguredFonts,
                  eInkEnabled: globalSettingState.eInkSetting.enabled,
                  uiThemeStyle: effectiveUiStyle,
                  useResolvedColorScheme: host != null,
                  isAMOLED: host == null && globalSettingState.isAMOLED,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
