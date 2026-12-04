import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/model/vectory_document.dart';
import '../core/library/fill_library.dart';
import '../application/fill_library_controller.dart';
import 'editor_saved_colors.dart';
import '../rendering/fill_gradient.dart';
import 'editor_color_values.dart';
import 'editor_menu.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';

/// Reusable color controls: no document, selection, persistence or history here.
/// A shared library supplies immutable fills; application callbacks own previews.
final class EditorColorPicker extends StatefulWidget {
  const EditorColorPicker({
    required this.initialColor,
    required this.onChanged,
    required this.onApply,
    required this.onCancel,
    this.title = 'Relleno',
    this.showFillModes = true,
    this.library,
    this.onFillChanged,
    this.initialGradient,
    this.onGradientChanged,
    this.initialTexture,
    this.initialTextureLayers = const [],
    this.initialIncludeBaseColor = false,
    this.onTextureLayersChanged,
    this.loadTexture,
    super.key,
  });

  final String title;
  final bool showFillModes;
  final FillLibraryController? library;
  final ValueChanged<SavedFill>? onFillChanged;
  final FillGradient? initialGradient;
  final ValueChanged<FillGradient?>? onGradientChanged;
  final ImageTexture? initialTexture;
  final List<ImageTextureLayer> initialTextureLayers;
  final bool initialIncludeBaseColor;
  final void Function(List<ImageTextureLayer>, ArgbColor, bool)?
  onTextureLayersChanged;
  final Future<ImageTexture?> Function({required bool paste})? loadTexture;
  final Color initialColor;
  final ValueChanged<Color> onChanged;
  final ValueChanged<Color> onApply;
  final VoidCallback onCancel;

  @override
  State<EditorColorPicker> createState() => _EditorColorPickerState();
}

final class _EditorColorPickerState extends State<EditorColorPicker> {
  late HSVColor _color = HSVColor.fromColor(widget.initialColor);
  EditorColorFormat _format = EditorColorFormat.hex;
  final FocusScopeNode _panelFocus = FocusScopeNode();

  @override
  void dispose() {
    _panelFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  late _ColorMode _mode;
  late List<_GradientStopValue> _stops;
  late _GradientStopValue _selectedStop;
  bool _libraryExpanded = false;
  final ScrollController _scroll = ScrollController();
  late Color _gradientBaseColor = widget.initialColor;
  SavedFill get _currentFill => _usesGradientStops
      ? SavedFill(ArgbColor(_gradientBaseColor.toARGB32()), _gradient)
      : SavedFill(ArgbColor(_color.toColor().toARGB32()));
  double _angle = 0;
  Vec2 _center = const Vec2(.5, .5);
  double _radius = .5;
  bool get _usesGradientStops =>
      _mode != _ColorMode.solid && _mode != _ColorMode.image;
  late ArgbColor _textureBaseColor = ArgbColor(widget.initialColor.toARGB32());
  late final List<ImageTextureLayer> _textureLayers =
      widget.initialTextureLayers.isNotEmpty
      ? List.of(widget.initialTextureLayers)
      : widget.initialTexture == null
      ? <ImageTextureLayer>[]
      : [ImageTextureLayer(texture: widget.initialTexture!)];
  int _selectedTextureLayer = 0;
  late bool _includeBaseColor = widget.initialIncludeBaseColor;
  bool _loadingTexture = false;
  bool get _canAddTexture =>
      !_loadingTexture &&
      _textureLayers.length < ImageTextureLayer.maximumLayers;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialGradient;
    _mode =
        widget.initialTexture != null || widget.initialTextureLayers.isNotEmpty
        ? _ColorMode.image
        : initial == null
        ? _ColorMode.solid
        : _ColorMode.values.byName(initial.kind.name);
    _angle = initial?.angle ?? 0;
    _center = initial?.center ?? const Vec2(.5, .5);
    _radius = initial?.radius ?? .5;
    _stops = initial == null
        ? [
            _GradientStopValue(0, _color),
            _GradientStopValue(
              1,
              _color
                  .withHue((_color.hue + 48) % 360)
                  .withSaturation((_color.saturation + .16).clamp(0, 1))
                  .withValue(_color.value * .62),
            ),
          ]
        : [
            for (final stop in initial.stops)
              _GradientStopValue(
                stop.position,
                HSVColor.fromColor(Color(stop.color.value)),
              ),
          ];
    _selectedStop = _stops.first;
    if (initial != null) _color = _selectedStop.color;
  }

  FillGradient get _gradient {
    final sorted = [..._stops]
      ..sort((a, b) => a.position.compareTo(b.position));
    return FillGradient(
      kind: GradientKind.values.byName(_mode.name),
      angle: _angle,
      center: _center,
      radius: _radius,
      stops: [
        for (final stop in sorted)
          GradientStop(
            stop.position,
            ArgbColor(stop.color.toColor().toARGB32()),
          ),
      ],
    );
  }

  void _publish() {
    if (_mode == _ColorMode.image) {
      if (_textureLayers.isNotEmpty) _publishTextureLayers();
      return;
    }
    if (_mode == _ColorMode.solid) {
      _textureBaseColor = ArgbColor(_color.toColor().toARGB32());
    }
    if (widget.onFillChanged != null) {
      widget.onFillChanged!(_currentFill);
      return;
    }
    if (_usesGradientStops) {
      widget.onGradientChanged?.call(_gradient);
    } else {
      widget.onChanged(_color.toColor());
    }
  }

  void _publishTextureLayers() => widget.onTextureLayersChanged?.call(
    List.unmodifiable(_textureLayers),
    _textureBaseColor,
    _textureLayers.isNotEmpty && _includeBaseColor,
  );

  void _flushField() {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    _panelFocus.requestFocus();
  }

  void _setColor(HSVColor color) {
    setState(() {
      _color = color;
      if (_usesGradientStops) _selectedStop.color = color;
    });
    _publish();
  }

  void _setMode(_ColorMode mode) {
    _flushField();
    setState(() {
      if (!_usesGradientStops) {
        _selectedStop.color = _color;
        _gradientBaseColor = _color.toColor().withValues(alpha: 1);
      }
      if (_mode == _ColorMode.image && mode == _ColorMode.solid) {
        _color = HSVColor.fromColor(Color(_textureBaseColor.value));
      }
      _mode = mode;
      if (_usesGradientStops) _color = _selectedStop.color;
    });
    _publish();
  }

  Future<void> _readTexture({required bool paste}) async {
    final load = widget.loadTexture;
    if (!_canAddTexture || load == null) return;
    setState(() => _loadingTexture = true);
    final texture = await load(paste: paste);
    if (!mounted) return;
    setState(() {
      _loadingTexture = false;
      if (_mode == _ColorMode.image && texture != null) {
        final layer = ImageTextureLayer(texture: texture);
        _textureLayers.add(layer);
        _selectedTextureLayer = _textureLayers.length - 1;
      }
    });
    if (_mode == _ColorMode.image && texture != null) _publish();
  }

  ImageTextureLayer? get _selectedLayer => _textureLayers.isEmpty
      ? null
      : _textureLayers[_selectedTextureLayer
            .clamp(0, _textureLayers.length - 1)
            .toInt()];

  void _updateTextureLayer(
    ImageTextureLayer old, {
    TextureFillMode? mode,
    TextureScaleMode? scaleMode,
    double? scale,
    double? opacity,
  }) {
    final index = _textureLayers.indexWhere((item) => identical(item, old));
    if (index < 0) return;
    final replacement = ImageTextureLayer(
      texture: old.texture,
      mode: mode ?? old.mode,
      scaleMode: scaleMode ?? old.scaleMode,
      scale: scale ?? old.scale,
      opacity: opacity ?? old.opacity,
    );
    setState(() => _textureLayers[index] = replacement);
    _publish();
  }

  List<Widget> _textureControls() => [
    SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: const Text('Color bajo la textura'),
      value: _includeBaseColor,
      onChanged: (value) {
        setState(() => _includeBaseColor = value);
        _publish();
      },
    ),
    if (_selectedLayer case final layer?)
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(
          layer.texture.bytes,
          height: 128,
          cacheWidth: 256,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) =>
              const Text('No se pudo mostrar la textura.'),
        ),
      ),
    TextButton.icon(
      key: const Key('texture-open-file'),
      onPressed: _canAddTexture ? () => _readTexture(paste: false) : null,
      icon: const Icon(Icons.folder_open_rounded, size: 18),
      label: Text(_textureLayers.isEmpty ? 'Añadir imagen' : 'Añadir capa'),
    ),
    TextButton.icon(
      key: const Key('texture-paste-image'),
      onPressed: _canAddTexture ? () => _readTexture(paste: true) : null,
      icon: const Icon(Icons.content_paste_rounded, size: 18),
      label: const Text('Pegar imagen'),
    ),
    if (_loadingTexture) const LinearProgressIndicator(),
    for (var index = 0; index < _textureLayers.length; index++) ...[
      const SizedBox(height: 8),
      _textureLayerControls(index),
    ],
  ];

  Widget _textureLayerControls(int index) {
    final layer = _textureLayers[index];
    return Container(
      key: ValueKey('texture-layer-$index'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: EditorShellStyle.colorsOf(context).panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: EditorShellStyle.colorsOf(context).border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Capa ${index + 1}',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              IconButton(
                tooltip: 'Subir capa',
                onPressed: index > 0
                    ? () {
                        setState(() {
                          final item = _textureLayers.removeAt(index);
                          _textureLayers.insert(index - 1, item);
                          _selectedTextureLayer = index - 1;
                        });
                        _publish();
                      }
                    : null,
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
              ),
              IconButton(
                tooltip: 'Bajar capa',
                onPressed: index < _textureLayers.length - 1
                    ? () {
                        setState(() {
                          final item = _textureLayers.removeAt(index);
                          _textureLayers.insert(index + 1, item);
                          _selectedTextureLayer = index + 1;
                        });
                        _publish();
                      }
                    : null,
                icon: const Icon(Icons.arrow_downward_rounded, size: 18),
              ),
              IconButton(
                tooltip: 'Eliminar capa',
                onPressed: () {
                  setState(() {
                    _textureLayers.removeAt(index);
                    _selectedTextureLayer = _textureLayers.isEmpty
                        ? 0
                        : _selectedTextureLayer
                              .clamp(0, _textureLayers.length - 1)
                              .toInt();
                  });
                  _publishTextureLayers();
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
              ),
            ],
          ),
          SegmentedButton<TextureFillMode>(
            segments: const [
              ButtonSegment(
                value: TextureFillMode.stretch,
                label: Text('Rellenar'),
              ),
              ButtonSegment(
                value: TextureFillMode.tile,
                label: Text('Mosaico'),
              ),
            ],
            selected: {layer.mode},
            onSelectionChanged: (value) =>
                _updateTextureLayer(layer, mode: value.first),
          ),
          if (layer.mode == TextureFillMode.tile) ...[
            const SizedBox(height: 6),
            SegmentedButton<TextureScaleMode>(
              segments: const [
                ButtonSegment(
                  value: TextureScaleMode.fit,
                  label: Text('Ajustar'),
                ),
                ButtonSegment(
                  value: TextureScaleMode.numeric,
                  label: Text('Escala'),
                ),
              ],
              selected: {layer.scaleMode},
              onSelectionChanged: (value) =>
                  _updateTextureLayer(layer, scaleMode: value.first),
            ),
            if (layer.scaleMode == TextureScaleMode.numeric)
              EditorValueField(
                key: ValueKey('texture-scale-$index'),
                label: 'Escala de textura',
                displayLabel: 'Escala',
                suffix: '%',
                value: (layer.scale * 100).round().toString(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onCommit: (source) {
                  final value = double.tryParse(source.replaceAll(',', '.'));
                  if (value == null || !value.isFinite) return false;
                  _updateTextureLayer(
                    layer,
                    scale: (value.clamp(5, 6400) / 100).toDouble(),
                  );
                  return true;
                },
              ),
          ],
          Row(
            children: [
              const Text('Opacidad'),
              Expanded(
                child: Slider(
                  key: ValueKey('texture-opacity-$index'),
                  value: layer.opacity,
                  onChanged: (value) =>
                      _updateTextureLayer(layer, opacity: value),
                ),
              ),
              Text('${(layer.opacity * 100).round()}%'),
            ],
          ),
        ],
      ),
    );
  }

  void _selectStop(_GradientStopValue stop) {
    _flushField();
    setState(() {
      _selectedStop = stop;
      _color = stop.color;
    });
  }

  void _addStop(double position) {
    if (_stops.length >= 32) return;
    _flushField();
    final sorted = [..._stops]
      ..sort((a, b) => a.position.compareTo(b.position));
    Color color = sorted.last.color.toColor();
    if (position <= sorted.first.position) {
      color = sorted.first.color.toColor();
    } else {
      for (var i = 0; i < sorted.length - 1; i++) {
        final a = sorted[i], b = sorted[i + 1];
        if (position >= a.position && position <= b.position) {
          color = Color.lerp(
            a.color.toColor(),
            b.color.toColor(),
            b.position == a.position
                ? 0
                : (position - a.position) / (b.position - a.position),
          )!;
          break;
        }
      }
    }
    final stop = _GradientStopValue(position, HSVColor.fromColor(color));
    setState(() {
      _stops.add(stop);
      _selectedStop = stop;
      _color = stop.color;
    });
    _publish();
  }

  void _moveStop(_GradientStopValue stop, double position) {
    setState(() => stop.position = position.clamp(0, 1));
    _publish();
  }

  void _removeStop(_GradientStopValue stop) {
    if (_stops.length <= 2) return;
    _flushField();
    setState(() {
      _stops.remove(stop);
      if (identical(stop, _selectedStop)) {
        _selectedStop = _stops.first;
        _color = _selectedStop.color;
      }
    });
    _publish();
  }

  Widget _geometryField(
    String key,
    String label,
    double value,
    void Function(double) update, {
    double minimum = 0,
    double maximum = 100,
  }) => EditorValueField(
    key: ValueKey(key),
    label: label,
    displayLabel: switch (key) {
      'gradient-center-x' => 'X',
      'gradient-center-y' => 'Y',
      'gradient-position' => 'Pos.',
      'gradient-angle' => 'Ángulo',
      _ => 'Radio',
    },
    compact: true,
    labelOnRight: true,
    suffix: key == 'gradient-angle' ? '°' : '%',
    value: value.toStringAsFixed(1),
    onCommit: (text) {
      final parsed = double.tryParse(text.trim().replaceAll(',', '.'));
      if (parsed == null ||
          !parsed.isFinite ||
          parsed < minimum ||
          parsed > maximum) {
        return false;
      }
      setState(() => update(parsed));
      _publish();
      return true;
    },
  );

  void _updateGeometry(void Function() update) {
    _flushField();
    setState(update);
    _publish();
  }

  Widget _geometrySlider(
    String key,
    String label,
    double value,
    void Function(double) update, {
    double minimum = 0,
    double maximum = 100,
  }) => EditorControlRow(
    value: _geometryField(
      key,
      label,
      value,
      update,
      minimum: minimum,
      maximum: maximum,
    ),
    control: EditorControlSlider(
      key: ValueKey('$key-slider'),
      label: label,
      value: value,
      minimum: minimum,
      maximum: maximum,
      onChanged: (next) => _updateGeometry(() => update(next)),
    ),
  );

  Widget _angleControls() => EditorControlRow(
    controlSlots: 2,
    value: Column(
      children: [
        _geometryField(
          'gradient-angle',
          'Ángulo °',
          _angle * 180 / math.pi,
          (value) => _angle = value * math.pi / 180,
          minimum: -360,
          maximum: 360,
        ),
        const SizedBox(height: EditorControlStyle.rowGap),
        EditorPresetRow(
          children: [
            for (final preset in const [
              (id: 'horizontal', label: 'Horizontal', degrees: 0.0),
              (id: 'vertical', label: 'Vertical', degrees: 90.0),
              (id: 'diagonal-1', label: 'Diagonal 1', degrees: 45.0),
              (id: 'diagonal-2', label: 'Diagonal 2', degrees: 135.0),
            ])
              EditorPresetButton(
                key: ValueKey('gradient-preset-${preset.id}'),
                label: preset.label,
                selected:
                    math.cos(_angle - preset.degrees * math.pi / 180) > .999999,
                onPressed: () => _updateGeometry(
                  () => _angle = preset.degrees * math.pi / 180,
                ),
                child: Transform.rotate(
                  angle: preset.degrees * math.pi / 180,
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    size: EditorControlStyle.iconSize,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
    control: _AngleDial(
      angle: _angle,
      size: EditorControlStyle.groupWidthOf(context, 2),
      onChanged: (value) => _updateGeometry(() => _angle = value),
    ),
  );

  List<Widget> _gradientWidgets(bool touch) => [
    SizedBox(
      height: touch ? EditorControlStyle.touchButtonExtent : 27,
      child: _GradientStopEditor(
        key: const Key('gradient-stop-editor'),
        stops: _stops,
        selected: _selectedStop,
        onAdd: _addStop,
        onSelect: _selectStop,
        onMove: _moveStop,
        onRemove: _removeStop,
      ),
    ),
    EditorControlRow(
      controlSlots: 2,
      value: _geometryField(
        'gradient-position',
        'Posición %',
        _selectedStop.position * 100,
        (value) => _selectedStop.position = value / 100,
      ),
      control: Row(
        children: [
          Expanded(
            child: IconButton(
              key: const Key('gradient-add'),
              tooltip: 'Añadir parada',
              onPressed: _stops.length < 32 ? () => _addStop(.5) : null,
              icon: const Icon(Icons.add, size: EditorControlStyle.iconSize),
            ),
          ),
          Expanded(
            child: IconButton(
              key: const Key('gradient-remove'),
              tooltip: 'Eliminar parada',
              onPressed: _stops.length > 2
                  ? () => _removeStop(_selectedStop)
                  : null,
              icon: const Icon(Icons.remove, size: EditorControlStyle.iconSize),
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: EditorControlStyle.rowGap),
    if (_mode != _ColorMode.radial) _angleControls(),
    if (_mode != _ColorMode.linear) ...[
      if (_mode == _ColorMode.angular)
        const SizedBox(height: EditorControlStyle.rowGap),
      _geometrySlider(
        'gradient-center-x',
        'Centro X %',
        _center.x * 100,
        (value) => _center = Vec2(value / 100, _center.y),
      ),
      const SizedBox(height: EditorControlStyle.rowGap),
      _geometrySlider(
        'gradient-center-y',
        'Centro Y %',
        _center.y * 100,
        (value) => _center = Vec2(_center.x, value / 100),
      ),
    ],
    if (_mode == _ColorMode.radial) ...[
      const SizedBox(height: EditorControlStyle.rowGap),
      _geometrySlider(
        'gradient-radius',
        'Radio %',
        _radius * 100,
        (value) => _radius = value / 100,
        minimum: 1,
        maximum: 200,
      ),
    ],
    const SizedBox(height: EditorControlStyle.rowGap),
    SizedBox(
      key: const Key('gradient-preview'),
      height: 35,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: flutterFillGradient(_gradient),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    ),
    const SizedBox(height: 9),
  ];

  void _toggleLibrary() {
    _flushField();
    setState(() => _libraryExpanded = !_libraryExpanded);
    if (_libraryExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  void _selectSavedFill(SavedFill fill) {
    _flushField();
    setState(() {
      final gradient = fill.gradient;
      _gradientBaseColor = Color(fill.color.value);
      if (gradient == null) {
        _mode = _ColorMode.solid;
        _color = HSVColor.fromColor(Color(fill.color.value));
      } else {
        _mode = _ColorMode.values.byName(gradient.kind.name);
        _angle = gradient.angle;
        _center = gradient.center;
        _radius = gradient.radius;
        _stops = [
          for (final stop in gradient.stops)
            _GradientStopValue(
              stop.position,
              HSVColor.fromColor(Color(stop.color.value)),
            ),
        ];
        _selectedStop = _stops.first;
        _color = _selectedStop.color;
      }
    });
    _publish();
  }

  void _apply() {
    // Flush focus loss before applying a dirty field without pressing Enter.
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    widget.onApply(_color.toColor());
  }

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final color = _color.toColor();
    return FocusScope(
      node: _panelFocus,
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onCancel();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        key: const Key('color-editor-panel'),
        color: colors.canvas,
        elevation: 16,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final touch = EditorControlStyle.touchOf(context);
              final sliderHeight = touch ? 44.0 : 27.0;
              final pickerHeight = math.max(
                110.0,
                constraints.maxHeight -
                    34 -
                    9 -
                    (widget.showFillModes ? 43 : 0) -
                    12 -
                    9 -
                    sliderHeight * 2 -
                    8 -
                    44 -
                    (_usesGradientStops ? 180 : 0) -
                    (widget.library == null ? 0 : 100),
              );
              return ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 34,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.text,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              key: const Key('color-picker-apply'),
                              tooltip: 'Aplicar color',
                              onPressed: _apply,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 9),
                      if (widget.showFillModes)
                        _ColorModeBar(
                          selected: _mode,
                          onSelected: _setMode,
                          gradientsEnabled:
                              widget.onGradientChanged != null ||
                              widget.onFillChanged != null,
                          texturesEnabled:
                              widget.loadTexture != null &&
                              widget.onTextureLayersChanged != null,
                        ),
                      const SizedBox(height: 12),
                      if (_mode == _ColorMode.image)
                        ..._textureControls()
                      else ...[
                        if (_usesGradientStops) ..._gradientWidgets(touch),
                        SizedBox(
                          height: pickerHeight,
                          child: _SaturationValuePicker(
                            key: const Key('color-sv'),
                            color: _color,
                            onChanged: (saturation, value) => _setColor(
                              _color
                                  .withSaturation(saturation)
                                  .withValue(value),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        _ColorSlider(
                          key: const Key('color-hue'),
                          label: 'Tono',
                          formatValue: (value) => '${(value * 360).round()}°',
                          value: _color.hue / 360,
                          height: sliderHeight,
                          painter: const _HuePainter(),
                          onChanged: (value) =>
                              _setColor(_color.withHue(value * 360)),
                        ),
                        _ColorSlider(
                          key: const Key('color-alpha'),
                          label: 'Opacidad',
                          formatValue: (value) => '${(value * 100).round()}%',
                          value: _color.alpha,
                          height: sliderHeight,
                          painter: _AlphaPainter(_color.withAlpha(1).toColor()),
                          onChanged: (value) =>
                              _setColor(_color.withAlpha(value)),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: EditorValueField(
                                key: ValueKey('color-value-${_format.name}'),
                                label: 'Color ${_format.name.toUpperCase()}',
                                value: EditorColorValues.format(color, _format),
                                leading: EditorMenuButton<EditorColorFormat>(
                                  key: const Key('color-format-menu'),
                                  tooltip: 'Formato de color',
                                  width: EditorMenuStyle.compactWidth,
                                  onOpened: () {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    FocusManager.instance
                                        .applyFocusChangesIfNeeded();
                                  },
                                  onSelected: (value) =>
                                      setState(() => _format = value),
                                  itemBuilder: (context) => [
                                    for (final format
                                        in EditorColorFormat.values)
                                      EditorMenuItem(
                                        key: ValueKey(
                                          'color-format-${format.name}',
                                        ),
                                        value: format,
                                        child: Row(
                                          children: [
                                            Text(format.name.toUpperCase()),
                                            const Spacer(),
                                            if (format == _format)
                                              Icon(
                                                Icons.check_rounded,
                                                size: 17,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                  child: SizedBox(
                                    width: 45,
                                    height: 36,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          _format.name.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: colors.muted,
                                          ),
                                        ),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 14,
                                          color: colors.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                onCommit: (source) {
                                  final parsed = EditorColorValues.parse(
                                    source,
                                    _format,
                                    _color.toColor(),
                                  );
                                  if (parsed == null) return false;
                                  _setColor(HSVColor.fromColor(parsed));
                                  return true;
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 82,
                              child: EditorValueField(
                                key: const Key('color-opacity-field'),
                                label: 'Opacidad del color',
                                displayLabel: '',
                                labelOnRight: true,
                                suffix: '%',
                                value: '${(_color.alpha * 100).round()}',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                onCommit: (source) {
                                  final value = double.tryParse(
                                    source.trim().replaceAll(',', '.'),
                                  );
                                  if (value == null ||
                                      !value.isFinite ||
                                      value < 0 ||
                                      value > 100) {
                                    return false;
                                  }
                                  _setColor(_color.withAlpha(value / 100));
                                  return true;
                                },
                              ),
                            ),
                          ],
                        ),
                        if (widget.library case final library?) ...[
                          AnimatedBuilder(
                            animation: library,
                            builder: (context, _) {
                              if (!library.ready) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: library.error == null
                                      ? const Text(
                                          'Cargando biblioteca…',
                                          style: TextStyle(fontSize: 11),
                                        )
                                      : Column(
                                          children: [
                                            Text(
                                              library.error!,
                                              style: const TextStyle(
                                                fontSize: 11,
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: library.initialize,
                                              child: const Text('Reintentar'),
                                            ),
                                          ],
                                        ),
                                );
                              }
                              return Column(
                                children: [
                                  if (library.error != null)
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            library.error!,
                                            style: const TextStyle(
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: library.flush,
                                          child: const Text('Reintentar'),
                                        ),
                                      ],
                                    ),
                                  EditorSavedColorsSection(
                                    key: const Key('saved-library-view'),
                                    currentColor: _currentFill,
                                    library: library,
                                    readCurrentFill: () {
                                      _flushField();
                                      return _currentFill;
                                    },
                                    expanded: _libraryExpanded,
                                    onExpand: _toggleLibrary,
                                    onColorSelected: _selectSavedFill,
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

enum _ColorMode { solid, linear, radial, angular, image }

final class _ColorModeBar extends StatelessWidget {
  const _ColorModeBar({
    required this.selected,
    required this.onSelected,
    required this.gradientsEnabled,
    required this.texturesEnabled,
  });
  final _ColorMode selected;
  final ValueChanged<_ColorMode> onSelected;
  final bool gradientsEnabled;
  final bool texturesEnabled;
  bool enabled(_ColorMode mode) => switch (mode) {
    _ColorMode.solid => true,
    _ColorMode.image => texturesEnabled,
    _ => gradientsEnabled,
  };

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    return Container(
      height: 43,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.floating,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final mode in _ColorMode.values) ...[
            Expanded(
              child: Tooltip(
                message: switch (mode) {
                  _ColorMode.solid => 'Color sólido',
                  _ColorMode.linear => 'Degradado lineal',
                  _ColorMode.radial => 'Degradado circular',
                  _ColorMode.angular => 'Degradado angular',
                  _ColorMode.image => 'Textura de imagen',
                },
                child: Semantics(
                  button: true,
                  enabled: enabled(mode),
                  selected: mode == selected,
                  child: InkWell(
                    onTap: enabled(mode) ? () => onSelected(mode) : null,
                    child: Container(
                      key: ValueKey('color-mode-${mode.name}'),
                      decoration: BoxDecoration(
                        color: mode == selected
                            ? colors.hover
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Opacity(
                          opacity: enabled(mode) ? 1 : .35,
                          child: _ModeGlyph(mode),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (mode != _ColorMode.image)
              Container(width: 1, height: 22, color: colors.border),
          ],
        ],
      ),
    );
  }
}

final class _ModeGlyph extends StatelessWidget {
  const _ModeGlyph(this.mode);
  final _ColorMode mode;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    if (mode == _ColorMode.image) {
      return Icon(Icons.image_rounded, size: 21, color: colors.muted);
    }
    final light = colors.muted;
    final dark = colors.border;
    final Gradient gradient = switch (mode) {
      _ColorMode.solid => LinearGradient(colors: [light, light]),
      _ColorMode.linear => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [light, dark],
      ),
      _ColorMode.radial => RadialGradient(colors: [light, dark]),
      _ => SweepGradient(colors: [dark, light, dark]),
    };
    return Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: gradient,
        border: Border.all(color: colors.muted),
      ),
    );
  }
}

final class _SaturationValuePicker extends StatelessWidget {
  const _SaturationValuePicker({
    required this.color,
    required this.onChanged,
    super.key,
  });
  final HSVColor color;
  final void Function(double saturation, double value) onChanged;

  @override
  Widget build(BuildContext context) => _PickerSurface(
    label: 'Saturación y brillo',
    value:
        '${(color.saturation * 100).round()}%, ${(color.value * 100).round()}%',
    increasedValue:
        '${((color.saturation + .01).clamp(0, 1) * 100).round()}%, ${(color.value * 100).round()}%',
    decreasedValue:
        '${((color.saturation - .01).clamp(0, 1) * 100).round()}%, ${(color.value * 100).round()}%',
    onIncrease: () =>
        onChanged((color.saturation + .01).clamp(0, 1), color.value),
    onDecrease: () =>
        onChanged((color.saturation - .01).clamp(0, 1), color.value),
    onArrow: (key, step) {
      final saturation =
          color.saturation +
          (key == LogicalKeyboardKey.arrowRight
              ? step
              : key == LogicalKeyboardKey.arrowLeft
              ? -step
              : 0);
      final value =
          color.value +
          (key == LogicalKeyboardKey.arrowUp
              ? step
              : key == LogicalKeyboardKey.arrowDown
              ? -step
              : 0);
      onChanged(saturation.clamp(0, 1), value.clamp(0, 1));
    },
    onPosition: (position, size) => onChanged(
      (position.dx / size.width).clamp(0, 1),
      (1 - position.dy / size.height).clamp(0, 1),
    ),
    painter: _SaturationValuePainter(color),
    radius: 10,
  );
}

final class _ColorSlider extends StatelessWidget {
  const _ColorSlider({
    required this.label,
    required this.formatValue,
    required this.value,
    required this.height,
    required this.painter,
    required this.onChanged,
    super.key,
  });
  final String label;
  final String Function(double value) formatValue;
  final double value;
  final double height;
  final CustomPainter painter;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: _PickerSurface(
      label: label,
      value: formatValue(value),
      increasedValue: formatValue((value + .01).clamp(0, 1)),
      decreasedValue: formatValue((value - .01).clamp(0, 1)),
      onIncrease: () => onChanged((value + .01).clamp(0, 1)),
      onDecrease: () => onChanged((value - .01).clamp(0, 1)),
      onArrow: (key, step) => onChanged(
        (value +
                (key == LogicalKeyboardKey.arrowRight ||
                        key == LogicalKeyboardKey.arrowUp
                    ? step
                    : -step))
            .clamp(0, 1),
      ),
      onPosition: (position, size) =>
          onChanged((position.dx / size.width).clamp(0, 1)),
      painter: painter,
      foregroundPainter: _SliderThumbPainter(value),
    ),
  );
}

/// Pointer and keyboard share the same bounded updates. Focus is visible and
/// semantics exposes a numeric value rather than an unlabeled painted control.
final class _PickerSurface extends StatelessWidget {
  const _PickerSurface({
    required this.label,
    required this.value,
    required this.increasedValue,
    required this.decreasedValue,
    required this.onPosition,
    required this.onArrow,
    required this.onIncrease,
    required this.onDecrease,
    required this.painter,
    this.foregroundPainter,
    this.radius = 6,
  });
  final String label;
  final String value;
  final String increasedValue;
  final String decreasedValue;
  final void Function(Offset position, Size size) onPosition;
  final void Function(LogicalKeyboardKey key, double step) onArrow;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final CustomPainter painter;
  final CustomPainter? foregroundPainter;
  final double radius;

  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (node, event) {
      if ((event is KeyDownEvent || event is KeyRepeatEvent) &&
          [
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.arrowDown,
          ].contains(event.logicalKey)) {
        onArrow(
          event.logicalKey,
          HardwareKeyboard.instance.isShiftPressed ? .1 : .01,
        );
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: Builder(
      builder: (context) => Semantics(
        label: label,
        value: value,
        increasedValue: increasedValue,
        decreasedValue: decreasedValue,
        slider: true,
        onIncrease: onIncrease,
        onDecrease: onDecrease,
        child: LayoutBuilder(
          builder: (context, constraints) {
            void update(Offset position) {
              FocusManager.instance.primaryFocus?.unfocus();
              FocusManager.instance.applyFocusChangesIfNeeded();
              Focus.of(context).requestFocus();
              onPosition(position, constraints.biggest);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (event) => update(event.localPosition),
              onPanStart: (event) => update(event.localPosition),
              onPanUpdate: (event) =>
                  onPosition(event.localPosition, constraints.biggest),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  border: Focus.of(context).hasFocus
                      ? Border.all(color: Theme.of(context).colorScheme.primary)
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: CustomPaint(
                    painter: painter,
                    foregroundPainter: foregroundPainter,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

final class _SaturationValuePainter extends CustomPainter {
  const _SaturationValuePainter(this.color);
  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white,
            HSVColor.fromAHSV(1, color.hue, 1, 1).toColor(),
          ],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
    final point = Offset(
      color.saturation * size.width,
      (1 - color.value) * size.height,
    );
    canvas.drawCircle(point, 8, Paint()..color = const Color(0x66000000));
    canvas.drawCircle(point, 6, Paint()..color = color.withAlpha(1).toColor());
    canvas.drawCircle(
      point,
      6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_SaturationValuePainter oldDelegate) =>
      oldDelegate.color != color;
}

final class _HuePainter extends CustomPainter {
  const _HuePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, (size.height - 12) / 2, size.width, 12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xffff0000),
            Color(0xffffff00),
            Color(0xff00ff00),
            Color(0xff00ffff),
            Color(0xff0000ff),
            Color(0xffff00ff),
            Color(0xffff0000),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_HuePainter oldDelegate) => false;
}

final class _AlphaPainter extends CustomPainter {
  const _AlphaPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, (size.height - 12) / 2, size.width, 12);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)));
    canvas.drawRect(rect, Paint()..color = const Color(0xffbdbdbd));
    final dark = Paint()..color = const Color(0xff77777b);
    for (var y = 0; y < 3; y++) {
      for (var x = 0; x < (size.width / 5).ceil(); x++) {
        if ((x + y).isOdd) {
          canvas.drawRect(Rect.fromLTWH(x * 5, rect.top + y * 5, 5, 5), dark);
        }
      }
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(colors: [color.withValues(alpha: 0), color])
            .createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AlphaPainter oldDelegate) => oldDelegate.color != color;
}

final class _SliderThumbPainter extends CustomPainter {
  const _SliderThumbPainter(this.value);
  final double value;
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width <= 14
        ? size.width / 2
        : (value * size.width).clamp(7.0, size.width - 7.0);
    final center = Offset(x, size.height / 2);
    canvas.drawCircle(center, 9, Paint()..color = const Color(0xff111112));
    canvas.drawCircle(
      center,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_SliderThumbPainter oldDelegate) =>
      oldDelegate.value != value;
}

class _GradientStopValue {
  _GradientStopValue(this.position, this.color);

  double position;
  HSVColor color;
}

class _GradientStopEditor extends StatelessWidget {
  const _GradientStopEditor({
    super.key,
    required this.stops,
    required this.selected,
    required this.onAdd,
    required this.onSelect,
    required this.onMove,
    required this.onRemove,
  });

  final List<_GradientStopValue> stops;
  final _GradientStopValue selected;
  final ValueChanged<double> onAdd;
  final ValueChanged<_GradientStopValue> onSelect;
  final void Function(_GradientStopValue stop, double position) onMove;
  final ValueChanged<_GradientStopValue> onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).width < 900 ? 44 : 27,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final touch = EditorControlStyle.touchOf(context);
          final target = touch ? 44.0 : 24.0;
          final inset = target / 2;
          final trackWidth = constraints.maxWidth - inset * 2;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (event) {
              final position = ((event.localPosition.dx - inset) / trackWidth)
                  .clamp(0.0, 1.0);
              final hitsExisting = stops.any(
                (stop) => (stop.position - position).abs() * trackWidth <= 11,
              );
              if (!hitsExisting) onAdd(position);
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _GradientTrackPainter(stops: stops, inset: inset),
                  ),
                ),
                for (final stop in stops)
                  Positioned(
                    left: inset + stop.position * trackWidth - target / 2,
                    top: 0,
                    width: target,
                    height: constraints.maxHeight,
                    child: Focus(
                      onKeyEvent: (_, event) {
                        if (event is! KeyDownEvent) {
                          return KeyEventResult.ignored;
                        }
                        final key = event.logicalKey;
                        if (key == LogicalKeyboardKey.enter ||
                            key == LogicalKeyboardKey.space) {
                          onSelect(stop);
                          return KeyEventResult.handled;
                        }
                        if (key == LogicalKeyboardKey.delete ||
                            key == LogicalKeyboardKey.backspace) {
                          onRemove(stop);
                          return KeyEventResult.handled;
                        }
                        if (key == LogicalKeyboardKey.arrowLeft ||
                            key == LogicalKeyboardKey.arrowRight) {
                          onSelect(stop);
                          onMove(
                            stop,
                            stop.position +
                                (key == LogicalKeyboardKey.arrowRight
                                        ? 1
                                        : -1) *
                                    (HardwareKeyboard.instance.isShiftPressed
                                        ? .1
                                        : .01),
                          );
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: Semantics(
                        label: 'Parada ${stops.indexOf(stop) + 1}',
                        value: '${(stop.position * 100).round()}%',
                        increasedValue:
                            '${((stop.position + .01).clamp(0, 1) * 100).round()}%',
                        decreasedValue:
                            '${((stop.position - .01).clamp(0, 1) * 100).round()}%',
                        selected: identical(stop, selected),
                        button: true,
                        onTap: () => onSelect(stop),
                        onIncrease: () => onMove(stop, stop.position + .01),
                        onDecrease: () => onMove(stop, stop.position - .01),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelect(stop),
                          onHorizontalDragStart: (_) => onSelect(stop),
                          onHorizontalDragUpdate: (event) => onMove(
                            stop,
                            stop.position + event.delta.dx / trackWidth,
                          ),
                          onLongPress: () => onRemove(stop),
                          child: Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CustomPaint(
                                painter: _GradientStopPainter(
                                  color: stop.color.toColor(),
                                  selected: identical(stop, selected),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GradientTrackPainter extends CustomPainter {
  const _GradientTrackPainter({required this.stops, required this.inset});

  final List<_GradientStopValue> stops;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      inset,
      (size.height - 12) / 2,
      size.width - inset * 2,
      12,
    );
    final radius = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.save();
    canvas.clipRRect(radius);
    _paintCheckerboard(canvas, rect);
    final sorted = [...stops]
      ..sort((left, right) => left.position.compareTo(right.position));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [for (final stop in sorted) stop.color.toColor()],
          stops: [for (final stop in sorted) stop.position],
        ).createShader(rect),
    );
    canvas.restore();
    canvas.drawRRect(
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xff414146),
    );
  }

  @override
  bool shouldRepaint(covariant _GradientTrackPainter oldDelegate) => true;
}

class _GradientStopPainter extends CustomPainter {
  const _GradientStopPainter({required this.color, required this.selected});

  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, 9, Paint()..color = const Color(0xff111112));
    canvas.drawCircle(center, 7.5, Paint()..color = color);
    canvas.drawCircle(
      center,
      7.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xfff0f0f2),
    );
    if (selected) {
      canvas.drawCircle(
        Offset(center.dx, center.dy - 2),
        2,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_GradientStopPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.selected != selected;
}

void _paintCheckerboard(Canvas canvas, Rect rect) {
  canvas.drawRect(rect, Paint()..color = const Color(0xffbdbdbd));
  final paint = Paint()..color = const Color(0xff77777b);
  for (var y = 0; y < (rect.height / 6).ceil(); y++) {
    for (var x = 0; x < (rect.width / 6).ceil(); x++) {
      if ((x + y).isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(rect.left + x * 6, rect.top + y * 6, 6, 6),
          paint,
        );
      }
    }
  }
}

final class _AngleDial extends StatelessWidget {
  const _AngleDial({
    required this.angle,
    required this.size,
    required this.onChanged,
  });
  final double angle;
  final double size;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    void update(Offset position) {
      final vector = position - Offset(size / 2, size / 2);
      if (vector.distance > 3) onChanged(math.atan2(vector.dy, vector.dx));
    }

    return Semantics(
      label: 'Ángulo del gradiente',
      value: '${(angle * 180 / math.pi).round()} grados',
      increasedValue: '${(angle * 180 / math.pi).round() + 1} grados',
      decreasedValue: '${(angle * 180 / math.pi).round() - 1} grados',
      onIncrease: () => onChanged((angle + math.pi / 180) % (2 * math.pi)),
      onDecrease: () => onChanged((angle - math.pi / 180) % (2 * math.pi)),
      child: GestureDetector(
        key: const Key('gradient-angle-dial'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => update(details.localPosition),
        onPanStart: (details) => update(details.localPosition),
        onPanUpdate: (details) => update(details.localPosition),
        child: CustomPaint(
          size: Size.square(size),
          painter: _AngleDialPainter(
            angle,
            EditorShellStyle.colorsOf(context).muted,
            Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

final class _AngleDialPainter extends CustomPainter {
  const _AngleDialPainter(this.angle, this.border, this.accent);
  final double angle;
  final Color border, accent;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 6;
    final paint = Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(center, radius, paint);
    for (var i = 0; i < 12; i++) {
      final direction = Offset(
        math.cos(i * math.pi / 6),
        math.sin(i * math.pi / 6),
      );
      canvas.drawLine(
        center + direction * (radius - 4),
        center + direction * radius,
        paint,
      );
    }
    final tip =
        center + Offset(math.cos(angle), math.sin(angle)) * (radius - 3);
    paint
      ..color = accent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(center, tip, paint);
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(tip, 4, paint);
    canvas.drawCircle(center, 2, paint);
  }

  @override
  bool shouldRepaint(_AngleDialPainter old) =>
      angle != old.angle || border != old.border || accent != old.accent;
}
