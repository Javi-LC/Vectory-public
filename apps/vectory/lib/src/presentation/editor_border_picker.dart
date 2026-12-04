import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/model/vectory_document.dart';
import '../core/library/fill_library.dart';
import '../application/fill_library_controller.dart';
import 'editor_color_swatch.dart';
import 'editor_color_picker.dart';
import 'editor_color_values.dart';
import 'editor_icons.dart';
import 'editor_menu.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';

String borderStyleLabel(BorderLineStyle style) => switch (style) {
  BorderLineStyle.solid => 'Sólido',
  BorderLineStyle.dashed => 'Discontinuo',
  BorderLineStyle.dotted => 'Punteado',
};

/// Presentation-only draft. The owner supplies the preview and transaction.
final class EditorBorderPicker extends StatefulWidget {
  const EditorBorderPicker({
    required this.initialBorder,
    required this.onChanged,
    required this.onApply,
    required this.onCancel,
    this.separateSides = true,
    this.textNode = false,
    this.number = 1,
    this.library,
    this.loadTexture,
    super.key,
  });
  final NodeBorder initialBorder;
  final bool separateSides;
  final bool textNode;
  final int number;
  final FillLibraryController? library;
  final Future<ImageTexture?> Function({
    required bool paste,
    ImageTexture? replacing,
  })?
  loadTexture;
  final ValueChanged<NodeBorder> onChanged;
  final VoidCallback onApply;
  final VoidCallback onCancel;
  @override
  State<EditorBorderPicker> createState() => EditorBorderPickerState();
}

final class EditorBorderPickerState extends State<EditorBorderPicker> {
  late NodeBorder _border = widget.initialBorder;
  late bool _individual = !_border.widths.isUniform;
  NodeBorder? _colorStart;
  bool get _separateSides =>
      widget.separateSides &&
      (!widget.textNode || _border.textTarget == TextBorderTarget.frame);
  final FocusScopeNode _focus = FocusScopeNode();
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _update(NodeBorder value) {
    setState(() => _border = value);
    widget.onChanged(value);
  }

  void _flushField() {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    _focus.requestFocus();
  }

  void _apply() {
    _flushField();
    widget.onApply();
  }

  bool _width(String source, [NodeBorderSide? side]) {
    final value = double.tryParse(source.replaceAll(',', '.').trim());
    if (value == null ||
        !value.isFinite ||
        value < 0 ||
        value > NodeBorder.maximumWidth) {
      return false;
    }
    _update(
      _border.copyWith(
        widths: side == null
            ? BorderWidths.all(value)
            : _border.widths.withSide(side, value),
      ),
    );
    return true;
  }

  void _mode(bool individual) {
    _flushField();
    if (!individual && !_border.widths.isUniform) {
      _update(_border.copyWith(widths: BorderWidths.all(_border.widths.top)));
    }
    setState(() => _individual = individual);
  }

  void _openColor() {
    _flushField();
    setState(() => _colorStart = _border);
  }

  /// Escape/back from the containing route first closes the color sub-editor.
  bool cancelInnerEdit() {
    final color = _colorStart;
    if (color == null) return false;
    _flushField();
    _update(
      _border.copyWith(
        color: color.color,
        gradient: color.gradient,
        clearGradient: color.gradient == null,
        texture: color.texture,
        clearTexture: color.texture == null,
        textureLayers: color.textureLayers,
        includeBaseColor: color.includeBaseColor,
      ),
    );
    setState(() => _colorStart = null);
    _focus.requestFocus();
    return true;
  }

  Widget _patternNumber(
    String label,
    String key,
    double value,
    String suffix,
    double min,
    double max,
    NodeBorder Function(double) change, {
    double scale = 1,
  }) => _row(
    label,
    EditorValueField(
      key: ValueKey(key),
      label: '$label del patrón',
      displayLabel: '',
      labelOnRight: true,
      value: _number(value),
      suffix: suffix,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onCommit: (source) {
        final parsed = double.tryParse(source.replaceAll(',', '.').trim());
        if (parsed == null ||
            !parsed.isFinite ||
            parsed * scale < min ||
            parsed * scale > max) {
          return false;
        }
        _update(change(parsed * scale));
        return true;
      },
    ),
  );

  Widget _row(String label, Widget child) =>
      EditorPropertyRow(label: label, child: child);
  @override
  Widget build(BuildContext context) {
    if (_colorStart case final initial?) {
      return SizedBox(
        height: 660,
        child: EditorColorPicker(
          key: const Key('border-color-picker'),
          title: 'Color del borde',
          library: widget.library,
          initialGradient: initial.gradient,
          initialTexture: initial.texture,
          initialTextureLayers: initial.textureLayers,
          initialIncludeBaseColor: initial.includeBaseColor,
          loadTexture: widget.loadTexture == null
              ? null
              : ({required paste}) =>
                    widget.loadTexture!(paste: paste, replacing: null),
          onTextureLayersChanged: (layers, baseColor, includeBaseColor) =>
              _update(
                _border.copyWith(
                  color: baseColor,
                  textureLayers: layers,
                  clearTexture: true,
                  clearGradient: true,
                  includeBaseColor: includeBaseColor,
                ),
              ),
          initialColor: Color(initial.color.value),
          onChanged: (_) {},
          onFillChanged: (fill) => _update(
            _border.copyWith(
              color: fill.color,
              gradient: fill.gradient,
              clearGradient: fill.gradient == null,
              clearTexture: true,
              textureLayers: const [],
              includeBaseColor: false,
            ),
          ),
          onApply: (_) {
            if (_border.texture == null && _border.textureLayers.isEmpty) {
              widget.library?.remember(
                SavedFill(_border.color, _border.gradient),
              );
            }
            setState(() => _colorStart = null);
            _focus.requestFocus();
          },
          onCancel: cancelInnerEdit,
        ),
      );
    }
    final colors = EditorShellStyle.colorsOf(context);
    return FocusScope(
      node: _focus,
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onCancel();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        key: const Key('border-editor-panel'),
        color: colors.canvas,
        elevation: 16,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditorMenuStyle.radius),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EditorPanelHeader(
              title: 'Borde ${widget.number}',
              trailing: IconButton(
                key: const Key('border-picker-close'),
                tooltip: 'Cerrar borde',
                onPressed: _apply,
                constraints: BoxConstraints.tightFor(
                  width: EditorControlStyle.buttonExtentOf(context),
                  height: EditorControlStyle.buttonExtentOf(context),
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.close_rounded,
                  color: colors.muted,
                  size: EditorControlStyle.iconSize,
                ),
              ),
            ),
            Flexible(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _row(
                        'Color',
                        EditorValueField(
                          key: const Key('border-color-field'),
                          label: 'Color del borde hexadecimal',
                          displayLabel: '',
                          labelOnRight: true,
                          value: EditorColorValues.format(
                            Color(_border.color.value),
                            EditorColorFormat.hex,
                          ),
                          leading: InkWell(
                            key: const Key('border-color-button'),
                            onTap: _openColor,
                            borderRadius: BorderRadius.circular(
                              EditorControlStyle.buttonRadius,
                            ),
                            child: Tooltip(
                              message: 'Editar color del borde',
                              child: EditorColorSwatch(
                                texture: _border.texture,
                                textureLayers: _border.textureLayers,
                                color: Color(_border.color.value),
                                gradient: _border.gradient,
                                extent: 28,
                              ),
                            ),
                          ),
                          onCommit: (value) {
                            final parsed = EditorColorValues.parse(
                              value,
                              EditorColorFormat.hex,
                              Color(_border.color.value),
                            );
                            if (parsed == null) return false;
                            _update(
                              _border.copyWith(
                                color: ArgbColor(parsed.toARGB32()),
                                clearTexture: true,
                                textureLayers: const [],
                                includeBaseColor: false,
                              ),
                            );
                            return true;
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      _row(
                        'Grosor',
                        EditorControlRow(
                          controlSlots: 2,
                          value: EditorValueField(
                            key: const Key('border-width-field'),
                            label: 'Grosor del borde',
                            displayLabel: '',
                            labelOnRight: true,
                            value: _border.widths.isUniform
                                ? _number(_border.widths.top)
                                : 'Mixto',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onCommit: _width,
                          ),
                          control: Row(
                            children: [
                              EditorPanelIconButton(
                                key: const Key('border-width-uniform'),
                                icon: EditorGlyph.rectangle,
                                tooltip: 'Grosor uniforme',
                                selected: !_individual,
                                onPressed: () => _mode(false),
                              ),
                              EditorPanelIconButton(
                                key: const Key('border-width-sides'),
                                icon: EditorGlyph.borderSides,
                                tooltip: _separateSides
                                    ? 'Grosor por lado'
                                    : 'Esta forma usa un contorno uniforme',
                                selected: _individual,
                                onPressed: _separateSides
                                    ? () => _mode(true)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_individual) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final side in NodeBorderSide.values) ...[
                              if (side.index > 0)
                                const SizedBox(
                                  width: EditorControlStyle.smallGap,
                                ),
                              Expanded(
                                child: Column(
                                  children: [
                                    EditorValueField(
                                      key: ValueKey(
                                        'border-width-${side.name}',
                                      ),
                                      label: _sideLabel(side),
                                      displayLabel: '',
                                      labelOnRight: true,
                                      value: _number(_border.widths.at(side)),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      onCommit: (value) => _width(value, side),
                                    ),
                                    const SizedBox(
                                      height: EditorControlStyle.smallGap,
                                    ),
                                    Text(
                                      _sideAbbreviation(side),
                                      style: TextStyle(
                                        fontSize:
                                            EditorControlStyle.labelFontSize,
                                        color: colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      _row(
                        'Estilo',
                        EditorMenuButton<BorderLineStyle>(
                          key: const Key('border-style-menu'),
                          tooltip: 'Estilo del borde',
                          onOpened: _flushField,
                          onSelected: (style) {
                            _update(
                              _border.copyWith(
                                style: style,
                                cap: style == BorderLineStyle.dotted
                                    ? BorderCap.round
                                    : _border.cap,
                              ),
                            );
                            _focus.requestFocus();
                          },
                          itemBuilder: (_) => [
                            for (final style in BorderLineStyle.values)
                              EditorMenuItem(
                                key: ValueKey('border-style-${style.name}'),
                                value: style,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(borderStyleLabel(style)),
                                    ),
                                    if (style == _border.style)
                                      Icon(
                                        Icons.check_rounded,
                                        size: EditorControlStyle.iconSize,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                  ],
                                ),
                              ),
                          ],
                          child: Container(
                            constraints: const BoxConstraints(
                              minHeight: EditorControlStyle.fieldHeight,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: colors.control,
                              borderRadius: BorderRadius.circular(
                                EditorControlStyle.fieldRadius,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    borderStyleLabel(_border.style),
                                    style: TextStyle(
                                      fontSize: EditorControlStyle.fontSize,
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: colors.muted,
                                  size: EditorControlStyle.iconSize,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_border.style != BorderLineStyle.solid) ...[
                        const SizedBox(height: 12),
                        _patternNumber(
                          'Densidad',
                          'border-density',
                          _border.density * 100,
                          '%',
                          .25,
                          4,
                          (v) => _border.copyWith(density: v),
                          scale: .01,
                        ),
                        if (_border.style == BorderLineStyle.dashed) ...[
                          const SizedBox(height: 12),
                          _patternNumber(
                            'Tramo',
                            'border-dash-length',
                            _border.dashLength,
                            '×',
                            .25,
                            20,
                            (v) => _border.copyWith(dashLength: v),
                          ),
                          const SizedBox(height: 12),
                          _patternNumber(
                            'Espacio',
                            'border-gap-length',
                            _border.gapLength,
                            '×',
                            .25,
                            20,
                            (v) => _border.copyWith(gapLength: v),
                          ),
                        ],
                        const SizedBox(height: 12),
                        _row(
                          _border.style == BorderLineStyle.dotted
                              ? 'Puntos'
                              : 'Extremos',
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              for (final cap in BorderCap.values)
                                EditorPanelIconButton(
                                  key: ValueKey('border-cap-${cap.name}'),
                                  icon: cap == BorderCap.round
                                      ? EditorGlyph.capRound
                                      : EditorGlyph.capFlat,
                                  tooltip: cap == BorderCap.round
                                      ? 'Redondeados'
                                      : 'Rectos',
                                  selected: cap == _border.cap,
                                  onPressed: () {
                                    _flushField();
                                    _update(_border.copyWith(cap: cap));
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _row(
                        'Posición',
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            for (final alignment in BorderAlignment.values)
                              EditorPanelIconButton(
                                key: ValueKey(
                                  'border-alignment-${alignment.name}',
                                ),
                                icon: switch (alignment) {
                                  BorderAlignment.inside =>
                                    EditorGlyph.borderInside,
                                  BorderAlignment.center =>
                                    EditorGlyph.borderCenter,
                                  BorderAlignment.outside =>
                                    EditorGlyph.borderOutside,
                                },
                                tooltip: _alignmentLabel(alignment),
                                selected: alignment == _border.alignment,
                                onPressed: () {
                                  _flushField();
                                  _update(
                                    _border.copyWith(alignment: alignment),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                      if (widget.textNode) ...[
                        const SizedBox(height: 12),
                        _row(
                          'Contorno',
                          EditorPresetRow(
                            children: [
                              for (final target in TextBorderTarget.values)
                                EditorPresetButton(
                                  key: ValueKey(
                                    'border-text-target-${target.name}',
                                  ),
                                  label: target == TextBorderTarget.glyphs
                                      ? 'Letras'
                                      : 'Cuadro',
                                  selected: target == _border.textTarget,
                                  onPressed: () {
                                    _flushField();
                                    if (target == TextBorderTarget.glyphs) {
                                      _individual = false;
                                    }
                                    _update(
                                      _border.copyWith(
                                        textTarget: target,
                                        widths:
                                            target == TextBorderTarget.glyphs
                                            ? BorderWidths.all(
                                                _border.widths.top,
                                              )
                                            : _border.widths,
                                      ),
                                    );
                                  },
                                  child: Text(
                                    target == TextBorderTarget.glyphs
                                        ? 'Letras'
                                        : 'Cuadro',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: const Key('border-picker-cancel'),
                          onPressed: widget.onCancel,
                          child: const Text('Cancelar'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _number(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
String _sideLabel(NodeBorderSide side) => switch (side) {
  NodeBorderSide.top => 'Grosor superior',
  NodeBorderSide.right => 'Grosor derecho',
  NodeBorderSide.bottom => 'Grosor inferior',
  NodeBorderSide.left => 'Grosor izquierdo',
};
String _sideAbbreviation(NodeBorderSide side) => switch (side) {
  NodeBorderSide.top => 'Sup.',
  NodeBorderSide.right => 'Der.',
  NodeBorderSide.bottom => 'Inf.',
  NodeBorderSide.left => 'Izq.',
};
String _alignmentLabel(BorderAlignment alignment) => switch (alignment) {
  BorderAlignment.inside => 'Interior',
  BorderAlignment.center => 'Centro',
  BorderAlignment.outside => 'Exterior',
};
