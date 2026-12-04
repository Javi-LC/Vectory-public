import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/model/outer_shadow.dart';
import '../core/model/vectory_document.dart';
import '../core/library/fill_library.dart';
import '../application/fill_library_controller.dart';
import 'editor_color_picker.dart';
import 'editor_color_swatch.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';

/// Shared effect controls; the host owns the transaction and effect list.
final class EditorShadowPicker extends StatefulWidget {
  const EditorShadowPicker({
    required this.initialShadow,
    required this.onChanged,
    required this.onClose,
    required this.onCancel,
    this.number = 1,
    this.textNode = false,
    this.library,
    super.key,
  });
  final OuterShadow initialShadow;
  final ValueChanged<OuterShadow> onChanged;
  final VoidCallback onClose, onCancel;
  final int number;
  final bool textNode;
  final FillLibraryController? library;
  @override
  State<EditorShadowPicker> createState() => _EditorShadowPickerState();
}

final class _EditorShadowPickerState extends State<EditorShadowPicker> {
  late OuterShadow _shadow = widget.initialShadow;
  OuterShadow? _colorStart;
  final _focus = FocusScopeNode();
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _update(OuterShadow value) {
    setState(() => _shadow = value);
    widget.onChanged(value);
  }

  void _flush() {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    _focus.requestFocus();
  }

  void _close() {
    _flush();
    widget.onClose();
  }

  void _cancel() {
    if (_colorStart case final start?) {
      _update(start);
      setState(() => _colorStart = null);
    } else {
      widget.onCancel();
    }
  }

  String _kindLabel(ShadowKind kind) => switch (kind) {
    ShadowKind.traditional => 'Tradicional',
    ShadowKind.studio => 'Suelo',
    ShadowKind.wall => 'Pared',
  };

  Widget _kindButton(ShadowKind kind) => EditorPresetButton(
    key: ValueKey('shadow-kind-${kind.name}'),
    label: _kindLabel(kind),
    selected: _shadow.kind == kind,
    onPressed: () {
      _flush();
      _update(_shadow.copyWith(kind: kind));
    },
    child: Text(_kindLabel(kind)),
  );

  Widget _kindControls() => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth >= 240) {
        return EditorPresetRow(
          children: [for (final kind in ShadowKind.values) _kindButton(kind)],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _kindButton(ShadowKind.traditional),
          const SizedBox(height: 6),
          EditorPresetRow(
            children: [
              _kindButton(ShadowKind.studio),
              _kindButton(ShadowKind.wall),
            ],
          ),
        ],
      );
    },
  );

  Widget _number(
    String label,
    String id,
    double value,
    double min,
    double max,
    OuterShadow Function(double) next, {
    String suffix = 'px',
  }) {
    return EditorPropertyRow(
      label: label,
      child: EditorControlRow(
        value: EditorValueField(
          key: ValueKey('shadow-$id'),
          label: label,
          value: value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1),
          displayLabel: '',
          labelOnRight: true,
          suffix: suffix,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onCommit: (text) {
            final v = double.tryParse(text.replaceAll(',', '.'));
            if (v == null || !v.isFinite || v < min || v > max) return false;
            _update(next(v));
            return true;
          },
        ),
        control: EditorControlSlider(
          value: value,
          label: label,
          minimum: min,
          maximum: max,
          onChanged: (v) {
            _flush();
            _update(next(v));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_colorStart != null) {
      return SizedBox(
        height: 660,
        child: EditorColorPicker(
          initialColor: Color(_shadow.color.value),
          initialGradient: _shadow.gradient,
          title: 'Color de sombra',
          library: widget.library,
          onChanged: (_) {},
          onFillChanged: (fill) => _update(
            _shadow.copyWith(
              color: fill.color,
              gradient: fill.gradient,
              clearGradient: fill.gradient == null,
            ),
          ),
          onApply: (_) {
            widget.library?.remember(
              SavedFill(_shadow.color, _shadow.gradient),
            );
            setState(() => _colorStart = null);
          },
          onCancel: _cancel,
        ),
      );
    }
    final colors = EditorShellStyle.colorsOf(context);
    return FocusScope(
      node: _focus,
      autofocus: true,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EditorPanelHeader(
              title: 'Sombra ${widget.number}',
              trailing: IconButton(
                key: const Key('shadow-close'),
                tooltip: 'Cerrar sombra',
                onPressed: _close,
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EditorPropertyRow(label: 'Tipo', child: _kindControls()),
                  const SizedBox(height: 12),
                  EditorPropertyRow(
                    label: 'Color',
                    child: InkWell(
                      key: const Key('shadow-color'),
                      onTap: () {
                        _flush();
                        setState(() => _colorStart = _shadow);
                      },
                      borderRadius: BorderRadius.circular(
                        EditorControlStyle.fieldRadius,
                      ),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: colors.control,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            EditorColorSwatch(
                              color: Color(_shadow.color.value),
                              gradient: _shadow.gradient,
                              extent: 28,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _shadow.gradient == null
                                  ? '#${(_shadow.color.value & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}'
                                  : 'Gradiente',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_shadow.kind == ShadowKind.traditional) ...[
                    _number(
                      'Posición X',
                      'x',
                      _shadow.offset.x,
                      -200,
                      200,
                      (v) =>
                          _shadow.copyWith(offset: Vec2(v, _shadow.offset.y)),
                    ),
                    const SizedBox(height: 12),
                    _number(
                      'Posición Y',
                      'y',
                      _shadow.offset.y,
                      -200,
                      200,
                      (v) =>
                          _shadow.copyWith(offset: Vec2(_shadow.offset.x, v)),
                    ),
                  ] else if (_shadow.kind == ShadowKind.studio) ...[
                    _number(
                      'Alcance',
                      'length',
                      _shadow.projection.length,
                      ShadowProjection.minimumLength,
                      ShadowProjection.maximumLength,
                      (v) => _shadow.copyWith(
                        projection: _shadow.projection.copyWith(length: v),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _number(
                      'Dirección',
                      'angle',
                      _shadow.projection.angle,
                      -ShadowProjection.maximumAngle,
                      ShadowProjection.maximumAngle,
                      (v) => _shadow.copyWith(
                        projection: _shadow.projection.copyWith(angle: v),
                      ),
                      suffix: '°',
                    ),
                    const SizedBox(height: 12),
                    _number(
                      'Altura',
                      'elevation',
                      _shadow.projection.elevation,
                      0,
                      ShadowProjection.maximumElevation,
                      (v) => _shadow.copyWith(
                        projection: _shadow.projection.copyWith(elevation: v),
                      ),
                    ),
                  ] else ...[
                    _number(
                      'Separación',
                      'separation',
                      _shadow.wall.separation,
                      0,
                      ShadowWallProjection.maximumSeparation,
                      (v) => _shadow.copyWith(
                        wall: _shadow.wall.copyWith(separation: v),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _number(
                      'Dirección',
                      'wall-angle',
                      _shadow.wall.angle,
                      -ShadowWallProjection.maximumAngle,
                      ShadowWallProjection.maximumAngle,
                      (v) => _shadow.copyWith(
                        wall: _shadow.wall.copyWith(angle: v),
                      ),
                      suffix: '°',
                    ),
                  ],
                  const SizedBox(height: 12),
                  _number(
                    _shadow.kind == ShadowKind.traditional
                        ? 'Desenfoque'
                        : 'Suavidad',
                    'blur',
                    _shadow.blur,
                    0,
                    OuterShadow.maximumBlur,
                    (v) => _shadow.copyWith(blur: v),
                  ),
                  if (_shadow.kind == ShadowKind.traditional) ...[
                    const SizedBox(height: 12),
                    _number(
                      'Expansión',
                      'spread',
                      _shadow.spread,
                      -64,
                      128,
                      (v) => _shadow.copyWith(spread: v),
                    ),
                  ],
                  const SizedBox(height: 16),
                  EditorPresetRow(
                    children: [
                      if (_shadow.kind == ShadowKind.studio)
                        EditorPresetButton(
                          key: const Key('shadow-preset-Estudio'),
                          label: 'Suelo',
                          onPressed: () {
                            _flush();
                            _update(
                              _shadow.copyWith(
                                kind: ShadowKind.studio,
                                projection: ShadowProjection.defaults,
                                color: const ArgbColor(0x90000000),
                                clearGradient: true,
                                blur: 32,
                              ),
                            );
                          },
                          child: const Text('Suelo'),
                        ),
                      if (_shadow.kind == ShadowKind.wall)
                        EditorPresetButton(
                          key: const Key('shadow-preset-Pared'),
                          label: 'Pared',
                          onPressed: () {
                            _flush();
                            _update(
                              _shadow.copyWith(
                                kind: ShadowKind.wall,
                                wall: ShadowWallProjection.defaults,
                                color: const ArgbColor(0x48000000),
                                clearGradient: true,
                                blur: 24,
                              ),
                            );
                          },
                          child: const Text('Pared'),
                        ),
                      if (_shadow.kind == ShadowKind.traditional)
                        for (final (label, x, y, blur, spread) in [
                          ('Suave', 0.0, 12.0, 16.0, 0.0),
                          ('Dura', 8.0, 8.0, 0.0, 0.0),
                          ('Elevada', 0.0, 24.0, 32.0, 4.0),
                        ])
                          EditorPresetButton(
                            key: ValueKey('shadow-preset-$label'),
                            label: label,
                            onPressed: () {
                              _flush();
                              _update(
                                _shadow.copyWith(
                                  offset: Vec2(x, y),
                                  blur: blur,
                                  spread: spread,
                                ),
                              );
                            },
                            child: Text(label),
                          ),
                    ],
                  ),
                  if (widget.textNode) ...[
                    const SizedBox(height: 16),
                    EditorPropertyRow(
                      label: 'Contorno',
                      child: EditorPresetRow(
                        children: [
                          for (final target in TextBorderTarget.values)
                            EditorPresetButton(
                              key: ValueKey('shadow-target-${target.name}'),
                              label: target == TextBorderTarget.glyphs
                                  ? 'Letras'
                                  : 'Cuadro',
                              selected: target == _shadow.textTarget,
                              onPressed: () {
                                _flush();
                                _update(_shadow.copyWith(textTarget: target));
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
                  const SizedBox(height: 12),
                  EditorPropertyRow(
                    label: 'Visible',
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Switch(
                        key: const Key('shadow-enabled'),
                        value: _shadow.enabled,
                        onChanged: (v) {
                          _flush();
                          _update(_shadow.copyWith(enabled: v));
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const Key('shadow-cancel'),
                      onPressed: _cancel,
                      child: const Text('Cancelar'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
