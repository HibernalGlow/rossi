import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/more/more.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

@RoutePage()
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final isExpressive = ExpressiveThemeController.instance.isExpressiveTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: isExpressive
          ? scheme.surfaceContainerLowest
          : context.calm.bg,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 768),
            child: ListView(
              padding: isExpressive
                  ? const EdgeInsets.only(top: 16, bottom: 28)
                  : const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: [
                if (isExpressive) ...[
                  _buildHeroHeader(context),
                  const SizedBox(height: 12),
                ] else ...[
                  _buildCalmHeader(context),
                  const SizedBox(height: 6),
                ],
                const SettingsWidget(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// MD3 Expressive 非对称 Hero 品牌卡：与设置总览卡共享 28/28/28/8 轮廓与主色容器色阶。
  Widget _buildHeroHeader(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(ExpressiveShapeTokens.hero),
            topRight: Radius.circular(ExpressiveShapeTokens.hero),
            bottomLeft: Radius.circular(8),
            bottomRight: Radius.circular(ExpressiveShapeTokens.hero),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: ShapeDecoration(
                color: scheme.surfaceContainerLowest.withValues(alpha: 0.92),
                shape: const ExpressiveMorphBorder.staticShape(
                  ExpressiveButtonShape.cookie4Sided,
                ),
              ),
              child: const Center(child: BrandAppIcon(size: 46)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    appDisplayName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.settings.overviewSubtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.84),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ExpressiveStatusPill(
                        text: t.more.common,
                        icon: AppGlyphs.apps,
                        tone: ExpressiveTone.secondary,
                        compact: true,
                      ),
                      ExpressiveStatusPill(
                        text: t.settings.globalTitle,
                        icon: AppGlyphs.settings,
                        tone: ExpressiveTone.tertiary,
                        compact: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// CalmUI 原版轻盈居中品牌头：圆角图标 + 标题（无厚重卡片与描边）。
  Widget _buildCalmHeader(BuildContext context) {
    final c = context.calm;
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: c.shadowMd,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: const BrandAppIcon(size: 76),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          appDisplayName,
          textHeightBehavior: kCalmTextHeightBehavior,
          strutStyle: calmStrut(20),
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: c.text,
            height: 1.2,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}
