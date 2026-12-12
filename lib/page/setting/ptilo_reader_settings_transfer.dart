import 'package:flutter/material.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show CalmToast, CalmTone, showVenireDialog;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart' show logger;

import 'package:venire_design_system/icons.dart';
/// User-initiated, directional copies. Merely opening or editing either
/// profile never overwrites the other.
class PtiloReaderSettingsTransfer extends StatefulWidget {
  const PtiloReaderSettingsTransfer({super.key, required this.profile});

  final EmbeddedReaderSettingsCubit profile;

  @override
  State<PtiloReaderSettingsTransfer> createState() =>
      _PtiloReaderSettingsTransferState();
}

class _PtiloReaderSettingsTransferState
    extends State<PtiloReaderSettingsTransfer> {
  bool _busy = false;

  Future<void> _transfer({required bool importing}) async {
    if (_busy) return;
    final translations = context.t;
    final labels = translations.embeddedReader;
    final action = importing ? labels.importFromRossi : labels.exportToRossi;
    final profile = widget.profile;
    setState(() => _busy = true);
    try {
      final confirmed = await showVenireDialog<bool>(
        context: context,
        title: action,
        icon: Icons.swap_horiz_rounded,
        builder: (_) => Text(
          importing ? labels.confirmImport : labels.confirmExport,
        ),
        actionsBuilder: (dialogContext) => [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(translations.common.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(labels.replace),
          ),
        ],
      );
      if (confirmed != true || !mounted) return;
      final destination = importing ? profile : profile.rossi;
      final source = importing ? profile.rossi : profile;
      await destination.copyReaderSettingsFrom(source);
      if (mounted) _showResult(labels.transferSaved);
    } catch (error, stack) {
      logger.e(
        'Reader settings transfer failed',
        error: error,
        stackTrace: stack,
      );
      if (mounted) _showResult(labels.transferFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showResult(String message) => CalmToast.show(
        context,
        title: message,
        tone: CalmTone.info,
      );

  @override
  Widget build(BuildContext context) {
    final labels = context.t.embeddedReader;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(labels.profileDescription),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                label: Text(labels.importFromRossi),
                icon: const GlyphIcon(AppGlyphs.download),
                onPressed: _busy ? null : () => _transfer(importing: true),
              ),
              FilledButton.tonalIcon(
                label: Text(labels.exportToRossi),
                icon: const GlyphIcon(AppGlyphs.upload),
                onPressed: _busy ? null : () => _transfer(importing: false),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
