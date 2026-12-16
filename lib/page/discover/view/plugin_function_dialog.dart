import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/discover/view/discover_scheme_renderer.dart';
import 'package:zephyr/page/plugin_function/cubit/plugin_function_cubit.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 插件函数弹窗的内容由插件加载，弹出和拖动由共享路由处理。
class PluginFunctionDialog extends StatelessWidget {
  const PluginFunctionDialog({
    super.key,
    required this.from,
    required this.functionId,
    required this.title,
    required this.onAction,
    required this.isBottomSheet,
  });

  final String from;
  final String functionId;
  final String title;
  final Future<void> Function(
    Map<String, dynamic> action, [
    BuildContext? coverContext,
  ])
  onAction;
  final bool isBottomSheet;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          PluginFunctionCubit()..load(from: from, functionId: functionId),
      child: CalmDialogSurface(
        title: title,
        icon: Icons.widgets_outlined,
        isBottomSheet: isBottomSheet,
        body: SizedBox(
          width: double.infinity,
          height: 320,
          child: BlocBuilder<PluginFunctionCubit, PluginFunctionState>(
            builder: (context, state) {
              final cubit = context.read<PluginFunctionCubit>();
              if (state.loading) {
                return Center(child: CalmLoading(label: t.common.loading));
              }

              if (state.error.isNotEmpty) {
                return Center(
                  child: CalmErrorState(
                    title: t.common.loadingFailed,
                    errorDetail: state.error,
                    retryLabel: t.common.retry,
                    onRetry: () =>
                        cubit.load(from: from, functionId: functionId),
                  ),
                );
              }

              final renderer = const DiscoverSchemeRenderer();
              return renderer.buildPage(
                context,
                from: from,
                scheme: state.scheme,
                data: state.data,
                onReachBottom: () async {},
                onAction: onAction,
                isLoadingMore: false,
                showLoadMoreRetry: false,
                onRetryLoadMore: () {},
              );
            },
          ),
        ),
        actions: [
          CalmButton(
            label: t.common.close,
            variant: CalmButtonVariant.ghost,
            size: CalmButtonSize.xs,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
