import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';

Future<void> showReaderTranslationEditor({
  required BuildContext context,
  required GpuPresentController presenter,
  required int index,
}) async {
  final layer = presenter.editableTranslationLayer(index);
  if (layer == null || layer.boxes.isEmpty) return;
  final edit = await showPopupPanel<({int box, String text})>(
    context: context,
    builder: (context) => ReaderTranslationEditPanel(layer: layer),
  );
  if (edit == null || !context.mounted) return;
  final ok = await presenter.editTranslationText(
    index: index,
    expected: layer,
    box: edit.box,
    text: edit.text,
  );
  if (!ok && context.mounted)
    showErrorToast(t.ocr.editCurrentTranslationFailed);
}

class ReaderTranslationEditPanel extends StatefulWidget {
  const ReaderTranslationEditPanel({super.key, required this.layer});

  final TranslatedPageLayer layer;

  @override
  State<ReaderTranslationEditPanel> createState() =>
      _ReaderTranslationEditPanelState();
}

class _ReaderTranslationEditPanelState
    extends State<ReaderTranslationEditPanel> {
  var _box = 0;
  late final _text = TextEditingController(text: widget.layer.boxes.first.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopupPanel(
      title: Text(t.ocr.editCurrentTranslation),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.ocr.editCurrentTranslationSubtitle),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _box,
            isExpanded: true,
            items: [
              for (final (i, block) in widget.layer.boxes.indexed)
                DropdownMenuItem(
                  value: i,
                  child: Text(
                    '${i + 1}. ${block.source}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _box = value);
              _text.text = widget.layer.boxes[value].text;
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.common.cancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, (box: _box, text: _text.text)),
          child: Text(t.common.apply),
        ),
      ],
    );
  }
}
