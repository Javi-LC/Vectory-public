import 'package:flutter/material.dart';

import 'design/ui_lab_design.dart';
import 'design/ui_lab_menu.dart';
import 'saved_colors_section.dart';

class MobileColorPanel extends StatefulWidget {
  const MobileColorPanel({super.key});

  @override
  State<MobileColorPanel> createState() => _MobileColorPanelState();
}

class _MobileColorPanelState extends State<MobileColorPanel> {
  Color _fill = const Color(0xff9362ef);
  double _opacity = 1;
  final double _radius = 12;
  final List<Color> _borders = [const Color(0xff44444b)];
  final List<_ShadowValue> _shadows = [
    const _ShadowValue(Color(0x66000000), 0, 8, 20),
  ];

  Future<void> _openFillEditor() async {
    final result = await showGeneralDialog<Color>(
      context: context,
      barrierColor: const Color(0x99000000),
      barrierDismissible: true,
      barrierLabel: 'Cerrar selector de color',
      transitionDuration: const Duration(milliseconds: 170),
      pageBuilder: (context, animation, secondaryAnimation) =>
          _ColorEditorDialog(initialColor: _fill),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(begin: .96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
    if (result != null) setState(() => _fill = result);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('mobile-color'),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
      decoration: const BoxDecoration(
        color: Color(0xff19191b),
        border: Border(top: BorderSide(color: Color(0xff343439))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final borderRows = _borders.isEmpty ? 1 : _borders.length;
          final shadowRows = _shadows.isEmpty ? 1 : _shadows.length;
          final rowCount = 3 + borderRows + shadowRows;
          final rowHeight = (constraints.maxHeight / rowCount).clamp(
            25.0,
            35.0,
          );
          return Column(
            children: [
              _InspectorRow(
                height: rowHeight,
                label: 'Opacidad',
                leading: const _PropertyDot(icon: Icons.opacity_rounded),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${(_opacity * 100).round()}%',
                        style: _valueStyle,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2,
                          activeTrackColor: context.uiColors.accent,
                          inactiveTrackColor: const Color(0xff3b3b40),
                          thumbColor: const Color(0xffeeeeef),
                          overlayShape: SliderComponentShape.noOverlay,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                        ),
                        child: Slider(
                          value: _opacity,
                          onChanged: (value) =>
                              setState(() => _opacity = value),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _InspectorRow(
                height: rowHeight,
                label: 'Relleno',
                child: _StyleChip(
                  key: const ValueKey('fill-chip'),
                  color: _fill,
                  text: '#${_hexFor(_fill)}',
                  onTap: _openFillEditor,
                  onRemove: () => setState(() => _fill = Colors.transparent),
                ),
              ),
              _InspectorRow(
                height: rowHeight,
                label: 'Radio',
                child: Row(
                  children: [
                    Expanded(child: _NumberChip(value: _radius)),
                    const SizedBox(width: 5),
                    const _CornerModeButton(),
                  ],
                ),
              ),
              for (var i = 0; i < _borders.length; i++)
                _InspectorRow(
                  height: rowHeight,
                  label: i == 0 ? 'Bordes' : '',
                  leading: i == 0
                      ? _AddButton(
                          onTap: () => setState(() {
                            if (_borders.length < 3) {
                              _borders.add(const Color(0xff686872));
                            }
                          }),
                        )
                      : null,
                  child: _StyleChip(
                    color: _borders[i],
                    text: 'Sólido · 1 px',
                    onTap: () {},
                    onRemove: () => setState(() => _borders.removeAt(i)),
                  ),
                ),
              if (_borders.isEmpty)
                _EmptyPropertyRow(
                  height: rowHeight,
                  label: 'Bordes',
                  onAdd: () =>
                      setState(() => _borders.add(const Color(0xff686872))),
                ),
              for (var i = 0; i < _shadows.length; i++)
                _InspectorRow(
                  height: rowHeight,
                  label: i == 0 ? 'Sombras' : '',
                  leading: i == 0
                      ? _AddButton(
                          onTap: () => setState(() {
                            if (_shadows.length < 3) {
                              _shadows.add(
                                const _ShadowValue(Color(0x52000000), 0, 4, 12),
                              );
                            }
                          }),
                        )
                      : null,
                  child: _StyleChip(
                    color: _shadows[i].color,
                    checker: true,
                    text:
                        '${_shadows[i].x.round()}, ${_shadows[i].y.round()}, ${_shadows[i].blur.round()}',
                    onTap: () {},
                    onRemove: () => setState(() => _shadows.removeAt(i)),
                  ),
                ),
              if (_shadows.isEmpty)
                _EmptyPropertyRow(
                  height: rowHeight,
                  label: 'Sombras',
                  onAdd: () => setState(
                    () => _shadows.add(
                      const _ShadowValue(Color(0x66000000), 0, 8, 20),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ShadowValue {
  const _ShadowValue(this.color, this.x, this.y, this.blur);
  final Color color;
  final double x;
  final double y;
  final double blur;
}

class _InspectorRow extends StatelessWidget {
  const _InspectorRow({
    required this.height,
    required this.label,
    required this.child,
    this.leading,
  });
  final double height;
  final String label;
  final Widget child;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(width: 20, child: leading),
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xffc5c5ca),
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _EmptyPropertyRow extends StatelessWidget {
  const _EmptyPropertyRow({
    required this.height,
    required this.label,
    required this.onAdd,
  });
  final double height;
  final String label;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return _InspectorRow(
      height: height,
      label: label,
      leading: _AddButton(onTap: onAdd),
      child: GestureDetector(
        onTap: onAdd,
        child: Container(
          height: height - 5,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xff222225),
            borderRadius: BorderRadius.circular(7),
          ),
          child: const Text(
            'Añadir…',
            style: TextStyle(color: Color(0xff77777e), fontSize: 10),
          ),
        ),
      ),
    );
  }
}

class _PropertyDot extends StatelessWidget {
  const _PropertyDot({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      Icon(icon, size: 12, color: const Color(0xffa7a7ad));
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: const Icon(
        Icons.add_circle_rounded,
        size: 13,
        color: Color(0xffa7a7ad),
      ),
    );
  }
}

class _StyleChip extends StatelessWidget {
  const _StyleChip({
    super.key,
    required this.color,
    required this.text,
    required this.onTap,
    required this.onRemove,
    this.checker = false,
  });
  final Color color;
  final String text;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final bool checker;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 29,
        padding: const EdgeInsets.fromLTRB(5, 3, 4, 3),
        decoration: BoxDecoration(
          color: const Color(0xff252528),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          children: [
            _ColorSwatch(color: color, checker: checker, size: 21),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: _valueStyle,
              ),
            ),
            IconButton(
              onPressed: onRemove,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 24, height: 24),
              icon: const Icon(
                Icons.close_rounded,
                size: 14,
                color: Color(0xff85858c),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberChip extends StatelessWidget {
  const _NumberChip({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 29,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xff252528),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text('${value.round()}', style: _valueStyle),
    );
  }
}

class _CornerModeButton extends StatelessWidget {
  const _CornerModeButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      height: 29,
      decoration: BoxDecoration(
        color: const Color(0xff252528),
        borderRadius: BorderRadius.circular(7),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Icon(Icons.crop_square_rounded, size: 15, color: Color(0xffdedee3)),
          Icon(Icons.fullscreen_rounded, size: 16, color: Color(0xff77777e)),
        ],
      ),
    );
  }
}

enum _ColorMode { solid, linear, radial, angular, image }

enum _ColorValueFormat { hex, rgb, hsl }

class _GradientStopValue {
  _GradientStopValue(this.position, this.color);

  double position;
  HSVColor color;
}

class _ColorEditorDialog extends StatefulWidget {
  const _ColorEditorDialog({required this.initialColor});
  final Color initialColor;

  @override
  State<_ColorEditorDialog> createState() => _ColorEditorDialogState();
}

class _ColorEditorDialogState extends State<_ColorEditorDialog> {
  late HSVColor _color;
  _ColorMode _mode = _ColorMode.solid;
  late final TextEditingController _hexController;
  late final List<_GradientStopValue> _stops;
  late _GradientStopValue _selectedStop;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _savedColorsKey = GlobalKey();
  _ColorValueFormat _valueFormat = _ColorValueFormat.hex;
  bool _savedColorsExpanded = false;

  bool get _usesGradientStops =>
      _mode == _ColorMode.linear ||
      _mode == _ColorMode.radial ||
      _mode == _ColorMode.angular;

  @override
  void initState() {
    super.initState();
    _color = HSVColor.fromColor(widget.initialColor);
    _stops = [
      _GradientStopValue(0, _color),
      _GradientStopValue(
        1,
        _color
            .withHue((_color.hue + 48) % 360)
            .withSaturation((_color.saturation + .16).clamp(0, 1))
            .withValue((_color.value * .62).clamp(0, 1)),
      ),
    ];
    _selectedStop = _stops.first;
    _hexController = TextEditingController(text: _hexFor(_color.toColor()));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _hexController.dispose();
    super.dispose();
  }

  void _syncValueText() {
    _hexController.text = switch (_valueFormat) {
      _ColorValueFormat.hex => _hexFor(_color.toColor()),
      _ColorValueFormat.rgb =>
        '${(_color.toColor().r * 255).round()}, ${(_color.toColor().g * 255).round()}, ${(_color.toColor().b * 255).round()}',
      _ColorValueFormat.hsl => _hslText(_color.toColor()),
    };
  }

  void _setColor(HSVColor value) {
    setState(() {
      _color = value;
      if (_usesGradientStops) _selectedStop.color = value;
      _syncValueText();
    });
  }

  void _setMode(_ColorMode mode) {
    setState(() {
      _mode = mode;
      if (_usesGradientStops) {
        _color = _selectedStop.color;
        _syncValueText();
      }
    });
  }

  void _selectStop(_GradientStopValue stop) {
    setState(() {
      _selectedStop = stop;
      _color = stop.color;
      _syncValueText();
    });
  }

  HSVColor _gradientColorAt(double position) {
    final sorted = [..._stops]
      ..sort((left, right) => left.position.compareTo(right.position));
    if (position <= sorted.first.position) return sorted.first.color;
    if (position >= sorted.last.position) return sorted.last.color;
    for (var i = 0; i < sorted.length - 1; i++) {
      final left = sorted[i];
      final right = sorted[i + 1];
      if (position >= left.position && position <= right.position) {
        final span = right.position - left.position;
        final amount = span == 0 ? 0.0 : (position - left.position) / span;
        return HSVColor.fromColor(
          Color.lerp(left.color.toColor(), right.color.toColor(), amount)!,
        );
      }
    }
    return sorted.last.color;
  }

  void _addStop(double position) {
    final stop = _GradientStopValue(position, _gradientColorAt(position));
    setState(() {
      _stops.add(stop);
      _selectedStop = stop;
      _color = stop.color;
      _syncValueText();
    });
  }

  void _moveStop(_GradientStopValue stop, double position) {
    setState(() => stop.position = position.clamp(0, 1));
  }

  void _removeStop(_GradientStopValue stop) {
    if (_stops.length <= 2) return;
    setState(() {
      final index = _stops.indexOf(stop);
      _stops.remove(stop);
      if (identical(_selectedStop, stop)) {
        _selectedStop = _stops[index.clamp(0, _stops.length - 1)];
        _color = _selectedStop.color;
        _syncValueText();
      }
    });
  }

  void _commitHex() {
    final text = _hexController.text.trim();
    Color? parsed;
    switch (_valueFormat) {
      case _ColorValueFormat.hex:
        var hex = text.replaceFirst('#', '');
        if (hex.length == 3) {
          hex = hex.split('').map((character) => '$character$character').join();
        }
        final value = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
        if (value != null) parsed = Color(0xff000000 | value);
      case _ColorValueFormat.rgb:
        final values = _numbersFrom(text);
        if (values.length >= 3) {
          parsed = Color.fromARGB(
            255,
            values[0].round().clamp(0, 255),
            values[1].round().clamp(0, 255),
            values[2].round().clamp(0, 255),
          );
        }
      case _ColorValueFormat.hsl:
        final values = _numbersFrom(text);
        if (values.length >= 3) {
          parsed = HSLColor.fromAHSL(
            1,
            values[0].clamp(0, 360),
            (values[1] / 100).clamp(0, 1),
            (values[2] / 100).clamp(0, 1),
          ).toColor();
        }
    }
    if (parsed == null) {
      _syncValueText();
      return;
    }
    _setColor(HSVColor.fromColor(parsed).withAlpha(_color.alpha));
  }

  void _setValueFormat(_ColorValueFormat format) {
    setState(() {
      _valueFormat = format;
      _syncValueText();
    });
  }

  void _toggleSavedColors() {
    setState(() => _savedColorsExpanded = !_savedColorsExpanded);
    if (_savedColorsExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  List<Widget> _gradientEditorWidgets() {
    if (!_usesGradientStops) return const [];
    return [
      _GradientStopEditor(
        key: const ValueKey('gradient-stop-editor'),
        stops: _stops,
        selected: _selectedStop,
        onAdd: _addStop,
        onSelect: _selectStop,
        onMove: _moveStop,
        onRemove: _removeStop,
      ),
      const SizedBox(height: 9),
    ];
  }

  Widget _buildPicker() {
    return _SaturationValuePicker(
      key: const ValueKey('color-sv'),
      color: _color,
      mode: _mode,
      onChanged: (saturation, value) =>
          _setColor(_color.withSaturation(saturation).withValue(value)),
    );
  }

  Widget _buildValueControls() {
    return Column(
      children: [
        const SizedBox(height: 9),
        _ColorSlider(
          key: const ValueKey('color-hue'),
          value: _color.hue / 360,
          painter: const _HuePainter(),
          onChanged: (value) => _setColor(_color.withHue(value * 360)),
        ),
        _ColorSlider(
          key: const ValueKey('color-alpha'),
          value: _color.alpha,
          painter: _AlphaPainter(_color.withAlpha(1).toColor()),
          onChanged: (value) => _setColor(_color.withAlpha(value)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _HexField(
                controller: _hexController,
                format: _valueFormat,
                onFormatChanged: _setValueFormat,
                onSubmitted: (_) => _commitHex(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 82,
              child: _ValueField(text: '${(_color.alpha * 100).round()}%'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSavedColorsSection() {
    return SavedColorsSection(
      key: _savedColorsKey,
      currentColor: _color.toColor(),
      expanded: _savedColorsExpanded,
      onExpand: _toggleSavedColors,
      onColorSelected: (color) => _setColor(HSVColor.fromColor(color)),
    );
  }

  Widget _buildEditorBody() {
    if (_savedColorsExpanded) {
      return ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          key: const ValueKey('color-editor-scroll'),
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              ..._gradientEditorWidgets(),
              SizedBox(height: 245, child: _buildPicker()),
              _buildValueControls(),
              _buildSavedColorsSection(),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        ..._gradientEditorWidgets(),
        Expanded(child: _buildPicker()),
        _buildValueControls(),
        _buildSavedColorsSection(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 22).clamp(280.0, 370.0);
            final height = (constraints.maxHeight - 32).clamp(430.0, 680.0);
            return Material(
              color: Colors.transparent,
              child: Container(
                key: const ValueKey('color-editor-dialog'),
                width: width,
                height: height,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                decoration: BoxDecoration(
                  color: const Color(0xff111112),
                  border: Border.all(color: const Color(0xff343438)),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x99000000),
                      blurRadius: 32,
                      offset: Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 34,
                      child: Row(
                        children: [
                          const Text(
                            'Relleno',
                            style: TextStyle(
                              color: Color(0xfff0f0f2),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () =>
                                Navigator.pop(context, _color.toColor()),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: Color(0xff88888f),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                    _ColorModeBar(selected: _mode, onChanged: _setMode),
                    const SizedBox(height: 12),
                    Expanded(child: _buildEditorBody()),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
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
      height: 27,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const inset = 9.0;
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
                    left: inset + stop.position * trackWidth - 9,
                    top: 4.5,
                    width: 18,
                    height: 18,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(stop),
                      onHorizontalDragStart: (_) => onSelect(stop),
                      onHorizontalDragUpdate: (event) => onMove(
                        stop,
                        stop.position + event.delta.dx / trackWidth,
                      ),
                      onLongPress: () => onRemove(stop),
                      child: CustomPaint(
                        painter: _GradientStopPainter(
                          color: stop.color.toColor(),
                          selected: identical(stop, selected),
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
    final rect = Rect.fromLTWH(inset, 7, size.width - inset * 2, 12);
    final radius = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.save();
    canvas.clipRRect(radius);
    _paintCheckerboard(canvas, rect, 6);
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

class _ColorModeBar extends StatelessWidget {
  const _ColorModeBar({required this.selected, required this.onChanged});
  final _ColorMode selected;
  final ValueChanged<_ColorMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 43,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xff202023),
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
                  _ColorMode.angular => 'Degradado radial',
                  _ColorMode.image => 'Textura de imagen',
                },
                child: GestureDetector(
                  key: ValueKey('color-mode-${mode.name}'),
                  onTap: () => onChanged(mode),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    decoration: BoxDecoration(
                      color: selected == mode
                          ? const Color(0xff49494d)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(child: _ModeGlyph(mode: mode)),
                  ),
                ),
              ),
            ),
            if (mode != _ColorMode.image)
              Container(width: 1, height: 22, color: const Color(0xff3b3b40)),
          ],
        ],
      ),
    );
  }
}

class _ModeGlyph extends StatelessWidget {
  const _ModeGlyph({required this.mode});
  final _ColorMode mode;

  @override
  Widget build(BuildContext context) {
    if (mode == _ColorMode.image) {
      return const Icon(
        Icons.image_rounded,
        size: 21,
        color: Color(0xffb8b8bd),
      );
    }
    final gradient = switch (mode) {
      _ColorMode.solid => const LinearGradient(
        colors: [Color(0xff77777c), Color(0xff77777c)],
      ),
      _ColorMode.linear => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffa8a8ad), Color(0xff303034)],
      ),
      _ColorMode.radial => const RadialGradient(
        colors: [Color(0xffaaaaaf), Color(0xff303034)],
      ),
      _ColorMode.angular => const SweepGradient(
        colors: [Color(0xff303034), Color(0xffaaaaaf), Color(0xff303034)],
      ),
      _ColorMode.image => null,
    };
    return Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: gradient,
        border: Border.all(color: const Color(0xff98989d)),
      ),
    );
  }
}

class _SaturationValuePicker extends StatelessWidget {
  const _SaturationValuePicker({
    super.key,
    required this.color,
    required this.mode,
    required this.onChanged,
  });
  final HSVColor color;
  final _ColorMode mode;
  final void Function(double saturation, double value) onChanged;

  void _update(Offset position, Size size) {
    onChanged(
      (position.dx / size.width).clamp(0, 1),
      (1 - position.dy / size.height).clamp(0, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (event) => _update(event.localPosition, constraints.biggest),
        onPanUpdate: (event) =>
            _update(event.localPosition, constraints.biggest),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: CustomPaint(
            painter: _SaturationValuePainter(color, mode),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _SaturationValuePainter extends CustomPainter {
  const _SaturationValuePainter(this.color, this.mode);
  final HSVColor color;
  final _ColorMode mode;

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
    if (mode != _ColorMode.solid) {
      final Gradient overlay = switch (mode) {
        _ColorMode.radial => RadialGradient(
          center: const Alignment(.35, -.4),
          colors: [Colors.white.withValues(alpha: .14), Colors.transparent],
        ),
        _ColorMode.angular => SweepGradient(
          colors: [
            Colors.white.withValues(alpha: .1),
            Colors.transparent,
            Colors.black.withValues(alpha: .15),
          ],
        ),
        _ => LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: .1), Colors.transparent],
        ),
      };
      canvas.drawRect(rect, Paint()..shader = overlay.createShader(rect));
    }
    final point = Offset(
      color.saturation * size.width,
      (1 - color.value) * size.height,
    );
    canvas.drawCircle(point, 8, Paint()..color = const Color(0x66000000));
    canvas.drawCircle(point, 6, Paint()..color = color.toColor());
    canvas.drawCircle(
      point,
      6.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_SaturationValuePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.mode != mode;
}

class _ColorSlider extends StatelessWidget {
  const _ColorSlider({
    super.key,
    required this.value,
    required this.painter,
    required this.onChanged,
  });
  final double value;
  final CustomPainter painter;
  final ValueChanged<double> onChanged;

  void _update(Offset position, double width) {
    onChanged((position.dx / width).clamp(0, 1));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (event) =>
            _update(event.localPosition, constraints.maxWidth),
        onPanUpdate: (event) =>
            _update(event.localPosition, constraints.maxWidth),
        child: SizedBox(
          width: double.infinity,
          height: 27,
          child: CustomPaint(
            painter: painter,
            foregroundPainter: _SliderThumbPainter(value),
          ),
        ),
      ),
    );
  }
}

class _HuePainter extends CustomPainter {
  const _HuePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 7, size.width, 12);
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AlphaPainter extends CustomPainter {
  const _AlphaPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 7, size.width, 12);
    _paintCheckerboard(canvas, rect, 5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()
        ..shader = LinearGradient(colors: [color.withValues(alpha: 0), color])
            .createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_AlphaPainter oldDelegate) => oldDelegate.color != color;
}

class _SliderThumbPainter extends CustomPainter {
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

class _HexField extends StatelessWidget {
  const _HexField({
    required this.controller,
    required this.format,
    required this.onFormatChanged,
    required this.onSubmitted,
  });
  final TextEditingController controller;
  final _ColorValueFormat format;
  final ValueChanged<_ColorValueFormat> onFormatChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: const Color(0xff252528),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Theme(
            data: Theme.of(context).copyWith(
              hoverColor: Colors.transparent,
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
            ),
            child: UiLabFadeMenuButton<_ColorValueFormat>(
              tooltip: 'Formato de color',
              onSelected: onFormatChanged,
              position: PopupMenuPosition.under,
              offset: const Offset(0, 5),
              constraints: const BoxConstraints(minWidth: 205, maxWidth: 245),
              itemBuilder: (context) => [
                for (final value in _ColorValueFormat.values)
                  PopupMenuItem(
                    value: value,
                    height: 43,
                    child: _FormatPopupRow(
                      value: value,
                      selected: value == format,
                    ),
                  ),
              ],
              child: SizedBox(
                width: 57,
                height: 42,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      format.name.toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xffbcbcc2),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 14,
                      color: Color(0xff88888f),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(width: 1, height: 22, color: const Color(0xff3b3b40)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Center(
                child: SizedBox(
                  height: 20,
                  child: TextField(
                    key: const ValueKey('color-hex'),
                    controller: controller,
                    textCapitalization: TextCapitalization.characters,
                    textAlignVertical: TextAlignVertical.center,
                    onSubmitted: onSubmitted,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.15,
                      color: Color(0xffeeeeef),
                    ),
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormatPopupRow extends StatelessWidget {
  const _FormatPopupRow({required this.value, required this.selected});

  final _ColorValueFormat value;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        children: [
          Icon(_formatIcon(value), size: 18, color: const Color(0xffeeeeef)),
          const SizedBox(width: 12),
          Text(
            value.name.toUpperCase(),
            style: const TextStyle(
              color: Color(0xffeeeeef),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          if (selected)
            Icon(
              Icons.check_rounded,
              size: 16,
              color: context.uiColors.accentSoft,
            ),
        ],
      ),
    );
  }
}

IconData _formatIcon(_ColorValueFormat value) => switch (value) {
  _ColorValueFormat.hex => Icons.tag_rounded,
  _ColorValueFormat.rgb => Icons.grid_view_rounded,
  _ColorValueFormat.hsl => Icons.tune_rounded,
};

class _ValueField extends StatelessWidget {
  const _ValueField({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: const Color(0xff252528),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text(
            text,
            style: const TextStyle(fontSize: 14, color: Color(0xffeeeeef)),
          ),
        ],
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.color,
    required this.checker,
    required this.size,
  });
  final Color color;
  final bool checker;
  final double size;
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: CustomPaint(
        painter: _SwatchPainter(color, checker),
        size: Size.square(size),
      ),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  const _SwatchPainter(this.color, this.checker);
  final Color color;
  final bool checker;
  @override
  void paint(Canvas canvas, Size size) {
    if (checker || color.a < 1) {
      _paintCheckerboard(canvas, Offset.zero & size, 5);
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SwatchPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.checker != checker;
}

void _paintCheckerboard(Canvas canvas, Rect rect, double square) {
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(5)));
  canvas.drawRect(rect, Paint()..color = const Color(0xffbdbdbd));
  final dark = Paint()..color = const Color(0xff77777b);
  for (var y = rect.top; y < rect.bottom; y += square) {
    for (var x = rect.left; x < rect.right; x += square) {
      final column = ((x - rect.left) / square).floor();
      final row = ((y - rect.top) / square).floor();
      if ((column + row).isEven) {
        canvas.drawRect(Rect.fromLTWH(x, y, square, square), dark);
      }
    }
  }
  canvas.restore();
}

String _hexFor(Color color) => (color.toARGB32() & 0x00ffffff)
    .toRadixString(16)
    .padLeft(6, '0')
    .toUpperCase();

List<double> _numbersFrom(String text) =>
    RegExp(r'-?\d+(?:[.,]\d+)?')
        .allMatches(text)
        .map((match) => double.parse(match.group(0)!.replaceAll(',', '.')))
        .toList();

String _hslText(Color color) {
  final hsl = HSLColor.fromColor(color);
  return '${hsl.hue.round()}, ${(hsl.saturation * 100).round()}%, ${(hsl.lightness * 100).round()}%';
}

const _valueStyle = TextStyle(
  color: Color(0xffe0e0e4),
  fontSize: 10.5,
  fontWeight: FontWeight.w500,
);
