import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/model/glass_material.dart';
import '../core/model/vectory_document.dart';
import 'editor_color_picker.dart';
import 'editor_color_swatch.dart';
import 'editor_panel_controls.dart';

/// Shared controls; the Lab owns previews, cancel and history.
final class EditorGlassPicker extends StatefulWidget {
  const EditorGlassPicker({
    required this.initialMaterial,
    required this.onChanged,
    required this.onClose,
    required this.onCancel,
    super.key,
  });
  final GlassMaterial initialMaterial;
  final ValueChanged<GlassMaterial> onChanged;
  final VoidCallback onClose, onCancel;
  @override
  State<EditorGlassPicker> createState() => _EditorGlassPickerState();
}

final class _EditorGlassPickerState extends State<EditorGlassPicker> {
  late GlassMaterial value = widget.initialMaterial;
  GlassMaterial? colorStart;
  final focus = FocusScopeNode();
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  void update(GlassMaterial next) {
    setState(() => value = next);
    widget.onChanged(next);
  }

  void flush() {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    focus.requestFocus();
  }

  void cancel() {
    if (colorStart case final start?) {
      update(start);
      setState(() => colorStart = null);
    } else {
      widget.onCancel();
    }
  }

  Widget number(
    String label,
    String id,
    double v,
    double min,
    double max,
    GlassMaterial Function(double) next, {
    String suffix = 'px',
  }) => EditorPropertyRow(
    label: label,
    child: EditorControlRow(
      value: EditorValueField(
        key: ValueKey('glass-$id'),
        label: label,
        value: v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1),
        displayLabel: '',
        labelOnRight: true,
        suffix: suffix,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onCommit: (text) {
          final parsed = double.tryParse(text.replaceAll(',', '.'));
          if (parsed == null ||
              !parsed.isFinite ||
              parsed < min ||
              parsed > max) {
            return false;
          }
          update(next(parsed));
          return true;
        },
      ),
      control: EditorControlSlider(
        value: v,
        label: label,
        minimum: min,
        maximum: max,
        onChanged: (v) {
          flush();
          update(next(v));
        },
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => FocusScope(
    node: focus,
    autofocus: true,
    child: CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): cancel},
      child: colorStart != null
          ? EditorColorPicker(
              initialColor: Color(value.tint.value),
              title: 'Tinte de cristal',
              showFillModes: false,
              onChanged: (color) =>
                  update(value.copyWith(tint: ArgbColor(color.toARGB32()))),
              onApply: (color) {
                update(value.copyWith(tint: ArgbColor(color.toARGB32())));
                setState(() => colorStart = null);
              },
              onCancel: cancel,
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EditorPanelHeader(
                    title: 'Cristal',
                    trailing: IconButton(
                      key: const Key('glass-close'),
                      tooltip: 'Cerrar cristal',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        flush();
                        widget.onClose();
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  EditorPresetRow(
                    children: [
                      for (final (label, preset) in [
                        ('Regular', GlassMaterial.regular),
                        ('Clear', GlassMaterial.clear),
                      ])
                        EditorPresetButton(
                          key: ValueKey('glass-preset-$label'),
                          label: label,
                          onPressed: () {
                            flush();
                            update(preset);
                          },
                          child: Text(label),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  number(
                    'Desenfoque',
                    'blur',
                    value.blur,
                    0,
                    32,
                    (v) => value.copyWith(blur: v),
                  ),
                  const SizedBox(height: 12),
                  number(
                    'Refracción',
                    'refraction',
                    value.refraction,
                    0,
                    24,
                    (v) => value.copyWith(refraction: v),
                  ),
                  const SizedBox(height: 12),
                  number(
                    'Grosor',
                    'thickness',
                    value.thickness,
                    4,
                    40,
                    (v) => value.copyWith(thickness: v),
                  ),
                  const SizedBox(height: 12),
                  number(
                    'Reflejo',
                    'reflection',
                    value.reflection * 100,
                    0,
                    100,
                    (v) => value.copyWith(reflection: v / 100),
                    suffix: '%',
                  ),
                  const SizedBox(height: 12),
                  EditorPropertyRow(
                    label: 'Tinte',
                    child: TextButton(
                      key: const Key('glass-tint'),
                      onPressed: () {
                        flush();
                        setState(() => colorStart = value);
                      },
                      child: Row(
                        children: [
                          EditorColorSwatch(
                            color: Color(value.tint.value),
                            extent: 22,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '#${value.tint.value.toRadixString(16).padLeft(8, '0').toUpperCase()}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    key: const Key('glass-cancel'),
                    onPressed: cancel,
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
    ),
  );
}
