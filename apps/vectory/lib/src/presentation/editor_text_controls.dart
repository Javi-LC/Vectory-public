import 'package:flutter/material.dart';

import '../application/editor_controller.dart';
import '../core/model/vectory_document.dart';
import 'editor_color_swatch.dart';
import 'editor_menu.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';

final class EditorTextControls extends StatelessWidget {
  const EditorTextControls({
    required this.controller,
    required this.node,
    required this.sizeField,
    required this.enabled,
    super.key,
  });

  final EditorController controller;
  final TextNode node;
  final Widget sizeField;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final format = node.format ?? const TextBlockFormat();
    final editable = enabled && node.canFormatText;
    final colors = EditorShellStyle.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EditorControlStyle.smallGap,
      children: [
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  node.format == null ? 'Inter Bold' : 'Inter variable',
                  style: TextStyle(fontSize: 12, color: colors.text),
                ),
              ),
            ),
            Expanded(
              child: _StylesButton(
                controller: controller,
                node: node,
                enabled: editable,
              ),
            ),
          ],
        ),
        EditorControlRow(
          value: sizeField,
          control: _weightField(controller, node, enabled: editable),
        ),
        EditorControlRow(
          value: _metric(
            'Interlineado',
            'Interl.',
            format.lineHeight,
            editable,
            (value) => _update(
              controller,
              node,
              (format) => format.copyWith(lineHeight: value),
            ),
          ),
          control: _metric(
            'Tracking',
            'Tracking',
            format.tracking,
            editable,
            (value) => _update(
              controller,
              node,
              (format) => format.copyWith(tracking: value),
            ),
          ),
        ),
        EditorPresetRow(
          children: [
            for (final alignment in TextBlockAlignment.values)
              EditorPresetButton(
                label: _alignmentLabel(alignment),
                selected: alignment == format.alignment,
                onPressed: editable
                    ? () => _update(
                        controller,
                        node,
                        (format) => format.copyWith(alignment: alignment),
                      )
                    : null,
                child: _alignmentIcon(alignment),
              ),
          ],
        ),
      ],
    );
  }
}

final class EditorCanvasTextBar extends StatelessWidget {
  const EditorCanvasTextBar({
    required this.controller,
    required this.node,
    required this.onEditColor,
    required this.colorPickerGroup,
    required this.compact,
    super.key,
  });

  final EditorController controller;
  final TextNode node;
  final ValueChanged<Offset> onEditColor;
  final Object colorPickerGroup;
  final bool compact;

  static const desktopWidth = 324.0;
  static const compactWidth = 300.0;
  static const height = 44.0;
  static const compactHeight = 52.0;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final format = node.format ?? const TextBlockFormat();
    final canFormat = node.canFormatText;
    final bold = format.weight >= 700;
    bool setSize(double value) =>
        controller.selectedNodeId == node.id &&
        value >= .01 &&
        value <= 1000000 &&
        controller.updateSelectedFontSize(value);
    return Material(
      color: colors.floating,
      elevation: 2,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          spacing: 4,
          children: [
            SizedBox(
              width: compact ? 44 : 34,
              child: Builder(
                builder: (context) => TapRegion(
                  groupId: colorPickerGroup,
                  child: EditorPresetButton(
                    label: 'Relleno del texto',
                    onPressed: () {
                      final box = context.findRenderObject();
                      if (box is RenderBox) {
                        onEditColor(box.localToGlobal(Offset.zero));
                      }
                    },
                    child: EditorColorSwatch(
                      color: Color(node.color.value),
                      gradient: node.gradient,
                      texture: node.texture,
                      textureLayers: node.textureLayers,
                      extent: 17,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: compact ? 44 : 29,
              child: EditorPresetButton(
                label: 'Negrita',
                selected: bold,
                onPressed: canFormat
                    ? () => _update(
                        controller,
                        node,
                        (format) => format.copyWith(weight: bold ? 400 : 700),
                      )
                    : null,
                child: const Icon(Icons.format_bold_rounded, size: 17),
              ),
            ),
            SizedBox(
              width: compact ? 44 : 29,
              child: EditorPresetButton(
                label: 'Subrayar',
                selected: format.underline,
                onPressed: canFormat
                    ? () => _update(
                        controller,
                        node,
                        (format) =>
                            format.copyWith(underline: !format.underline),
                      )
                    : null,
                child: const Icon(Icons.format_underline_rounded, size: 16),
              ),
            ),
            SizedBox(
              width: compact ? 58 : 53,
              child: compact
                  ? _selector<double>(
                      label: 'Tamaño del texto',
                      value: Text(
                        _metricLabel(node.fontSize),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      enabled: true,
                      entries: {
                        14: '14 px',
                        20: '20 px',
                        24: '24 px',
                        32: '32 px',
                        48: '48 px',
                        64: '64 px',
                      },
                      current: node.fontSize,
                      onSelected: setSize,
                      touchTarget: true,
                    )
                  : _metric(
                      'Tamaño del texto',
                      '',
                      node.fontSize,
                      true,
                      setSize,
                    ),
            ),
            Expanded(
              child: _StylesButton(
                controller: controller,
                node: node,
                enabled: canFormat,
              ),
            ),
            if (!compact)
              SizedBox(
                width: 36,
                child: _selector<TextBlockAlignment>(
                  label: 'Alineación del texto',
                  value: _alignmentIcon(format.alignment),
                  enabled: canFormat,
                  entries: {
                    for (final alignment in TextBlockAlignment.values)
                      alignment: _alignmentLabel(alignment),
                  },
                  current: format.alignment,
                  onSelected: (value) => _update(
                    controller,
                    node,
                    (format) => format.copyWith(alignment: value),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _weightField(
  EditorController controller,
  TextNode node, {
  required bool enabled,
}) {
  final weight = node.format?.weight ?? 700;
  const weights = {
    300: '300 Ligera',
    400: '400 Regular',
    500: '500 Media',
    600: '600 Seminegrita',
    700: '700 Negrita',
    800: '800 Extranegrita',
  };
  return _selector<int>(
    label: 'Peso de la fuente',
    value: Text(
      weights[weight] ?? '$weight',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    enabled: enabled,
    entries: weights,
    current: weight,
    onSelected: (value) =>
        _update(controller, node, (format) => format.copyWith(weight: value)),
  );
}

Widget _metric(
  String label,
  String suffix,
  double value,
  bool enabled,
  bool Function(double) commit,
) => EditorValueField(
  key: PageStorageKey(label),
  label: label,
  displayLabel: suffix,
  labelOnRight: true,
  value: _metricLabel(value),
  compact: true,
  enabled: enabled,
  keyboardType: const TextInputType.numberWithOptions(
    signed: true,
    decimal: true,
  ),
  onCommit: (input) {
    final value = double.tryParse(input.trim().replaceAll(',', '.'));
    return value != null && value.isFinite && commit(value);
  },
);

String _metricLabel(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

bool _update(
  EditorController controller,
  TextNode node,
  TextBlockFormat Function(TextBlockFormat) change,
) {
  final current = controller.selectedNode;
  return current is TextNode &&
      current.id == node.id &&
      controller.updateSelectedTextFormat(
        change(current.format ?? const TextBlockFormat()),
      );
}

String _alignmentLabel(TextBlockAlignment alignment) => switch (alignment) {
  TextBlockAlignment.left => 'Alinear texto a la izquierda',
  TextBlockAlignment.center => 'Centrar texto',
  TextBlockAlignment.right => 'Alinear texto a la derecha',
  TextBlockAlignment.justify => 'Justificar texto',
};

Widget _alignmentIcon(TextBlockAlignment alignment) => Icon(switch (alignment) {
  TextBlockAlignment.left => Icons.format_align_left_rounded,
  TextBlockAlignment.center => Icons.format_align_center_rounded,
  TextBlockAlignment.right => Icons.format_align_right_rounded,
  TextBlockAlignment.justify => Icons.format_align_justify_rounded,
}, size: 16);

Widget _selector<T>({
  required String label,
  required Widget value,
  required bool enabled,
  required Map<T, String> entries,
  required T current,
  required ValueChanged<T> onSelected,
  bool touchTarget = false,
}) => Builder(
  builder: (context) {
    final colors = EditorShellStyle.colorsOf(context);
    final field = Container(
      height: touchTarget
          ? EditorControlStyle.touchButtonExtent
          : EditorControlStyle.compactFieldHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: colors.control,
        borderRadius: BorderRadius.circular(EditorControlStyle.fieldRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: enabled ? colors.text : colors.muted,
                fontSize: 12,
              ),
              child: value,
            ),
          ),
          if (entries.length > 4)
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 14,
              color: colors.muted,
            ),
        ],
      ),
    );
    if (!enabled) return field;
    return EditorMenuButton<T>(
      tooltip: label,
      width: EditorMenuStyle.compactWidth,
      itemBuilder: (_) => [
        for (final entry in entries.entries)
          EditorMenuItem<T>(
            value: entry.key,
            child: Row(
              children: [
                Expanded(child: Text(entry.value)),
                if (entry.key == current)
                  const Icon(Icons.check_rounded, size: 15),
              ],
            ),
          ),
      ],
      onSelected: onSelected,
      child: field,
    );
  },
);

enum _TextPreset {
  title('Título', 52, 700, 1.1),
  subtitle('Subtítulo', 32, 600, 1.2),
  body('Cuerpo', 20, 400, 1.4),
  caption('Pie de texto', 14, 500, 1.3);

  const _TextPreset(this.label, this.size, this.weight, this.lineHeight);
  final String label;
  final double size;
  final int weight;
  final double lineHeight;
}

final class _StylesButton extends StatelessWidget {
  const _StylesButton({
    required this.controller,
    required this.node,
    required this.enabled,
  });
  final EditorController controller;
  final TextNode node;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final matching = _TextPreset.values
        .where(
          (preset) =>
              preset.size == node.fontSize &&
              preset.weight == node.format?.weight &&
              preset.lineHeight == node.format?.lineHeight,
        )
        .firstOrNull;
    final field = Container(
      alignment: Alignment.center,
      height: EditorControlStyle.touchOf(context)
          ? EditorControlStyle.touchButtonExtent
          : EditorControlStyle.compactFieldHeight,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: colors.control,
        borderRadius: BorderRadius.circular(EditorControlStyle.fieldRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              matching?.label ?? 'Estilos',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: enabled ? colors.text : colors.muted,
              ),
            ),
          ),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 14,
            color: colors.muted,
          ),
        ],
      ),
    );
    if (!enabled) return field;
    return EditorMenuButton<_TextPreset>(
      tooltip: 'Estilos de texto',
      itemBuilder: (context) => [
        const EditorMenuItem<_TextPreset>(
          enabled: false,
          height: 31,
          child: Text(
            'Estilos de texto',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        for (final preset in _TextPreset.values)
          EditorMenuItem<_TextPreset>(
            value: preset,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    preset.label,
                    style: TextStyle(fontWeight: FontWeight(preset.weight)),
                  ),
                ),
                if (preset == matching)
                  const Icon(Icons.check_rounded, size: 15)
                else
                  Text(
                    '${preset.size.toInt()} px',
                    style: TextStyle(
                      color: EditorShellStyle.colorsOf(context).muted,
                    ),
                  ),
              ],
            ),
          ),
      ],
      onSelected: (preset) {
        final current = controller.selectedNode;
        if (current is! TextNode || current.id != node.id) return;
        final format = current.format ?? const TextBlockFormat();
        controller.updateSelectedTextFormat(
          format.copyWith(weight: preset.weight, lineHeight: preset.lineHeight),
          fontSize: preset.size,
        );
      },
      child: field,
    );
  }
}
