import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/editor_controller.dart';
import '../core/model/vectory_document.dart';
import 'editor_shell_style.dart';

/// Approved Lab desktop pad. Only its value/gesture adapter differs: it edits
/// the real selection, previews without revisions, and commits once on release.
final class EditorPrecisionPad extends StatefulWidget {
  const EditorPrecisionPad({required this.controller, super.key});
  final EditorController controller;

  @override
  State<EditorPrecisionPad> createState() => _EditorPrecisionPadState();
}

final class _EditorPrecisionPadState extends State<EditorPrecisionPad> {
  static const _steps = [.1, .25, .5, 1.0, 2.0, 5.0, 10.0];
  double _sensitivity = 1;
  Offset _indicator = Offset.zero;
  Offset _pointerDelta = Offset.zero;
  Offset _delta = Offset.zero;
  Axis? _lockedAxis;
  bool _active = false;
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    // Removing the panel cancels an unfinished preview, never commits it.
    if (_active) widget.controller.cancelDrag(notify: false);
    _focus.dispose();
    super.dispose();
  }

  void _cancel() {
    if (!_active) return;
    widget.controller.cancelDrag();
    setState(() {
      _active = false;
      _indicator = Offset.zero;
      _pointerDelta = Offset.zero;
      _delta = Offset.zero;
      _lockedAxis = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    final sensitivityIndex = _steps
        .indexOf(_sensitivity)
        .clamp(0, _steps.length - 1);
    String deltaText(double value) =>
        value.abs() < .05 ? '0' : value.toStringAsFixed(1);
    return Focus(
      focusNode: _focus,
      onKeyEvent: (_, event) {
        if (_active &&
            event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _cancel();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Listener(
        onPointerSignal: (event) {
          if (event is! PointerScrollEvent) return;
          GestureBinding.instance.pointerSignalResolver.register(event, (_) {
            final index = _steps.indexOf(_sensitivity);
            setState(
              () => _sensitivity =
                  _steps[(index + (event.scrollDelta.dy > 0 ? -1 : 1)).clamp(
                    0,
                    _steps.length - 1,
                  )],
            );
          });
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.move,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RawGestureDetector(
                key: const Key('inspector-precision-pad'),
                behavior: HitTestBehavior.opaque,
                gestures: {
                  PanGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        PanGestureRecognizer
                      >(
                        PanGestureRecognizer.new,
                        (recognizer) => recognizer
                          ..gestureSettings = const DeviceGestureSettings(
                            touchSlop: 4,
                          )
                          ..onStart = _start
                          ..onUpdate = _update
                          ..onEnd = _end
                          ..onCancel = _cancel,
                      ),
                },
                child: Container(
                  height: 112,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: colors.pad,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: colors.border),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _PadPainter(
                                gridColor: colors.border,
                                axisColor: colors.muted,
                                accent: accent,
                                indicator: _indicator,
                                active: _active,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            top: 8,
                            child: Row(
                              children: [
                                _DeltaValue(
                                  label: 'X',
                                  value: deltaText(_delta.dx),
                                  colors: colors,
                                ),
                                const SizedBox(width: 10),
                                _DeltaValue(
                                  label: 'Y',
                                  value: deltaText(_delta.dy),
                                  colors: colors,
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            left: 10,
                            bottom: 7,
                            child: Text(
                              'Shift restringe · Esc cancela',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: colors.muted.withValues(alpha: .8),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Icon(Icons.speed_rounded, size: 14, color: colors.muted),
                  const SizedBox(width: 5),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        activeTrackColor: accent,
                        inactiveTrackColor: colors.border,
                        thumbColor: colors.text,
                        overlayShape: SliderComponentShape.noOverlay,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 5,
                        ),
                        trackShape: const RoundedRectSliderTrackShape(),
                      ),
                      child: Slider(
                        key: const Key('inspector-pad-sensitivity'),
                        min: 0,
                        max: (_steps.length - 1).toDouble(),
                        divisions: _steps.length - 1,
                        value: sensitivityIndex.toDouble(),
                        onChanged: (value) => setState(
                          () => _sensitivity = _steps[value.round()],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${_sensitivity < 1 ? _sensitivity.toString() : _sensitivity.toInt()} px',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 10,
                        color: colors.text.withValues(alpha: .86),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _start(DragStartDetails _) {
    _focus.requestFocus();
    _active = widget.controller.beginSelectionMove();
  }

  void _update(DragUpdateDetails details) {
    if (!_active) return;
    var movement = details.delta;
    if (HardwareKeyboard.instance.isShiftPressed) {
      _lockedAxis ??= movement.dx.abs() >= movement.dy.abs()
          ? Axis.horizontal
          : Axis.vertical;
      movement = _lockedAxis == Axis.horizontal
          ? Offset(movement.dx, 0)
          : Offset(0, movement.dy);
    } else {
      _lockedAxis = null;
    }
    _pointerDelta += movement;
    _delta += movement * (_sensitivity * .12);
    widget.controller.updateDrag(
      Vec2(_delta.dx, _delta.dy),
      bypassSnapping: true,
    );
    setState(() {
      _indicator = Offset(
        (_pointerDelta.dx * .5).clamp(-93, 93),
        (_pointerDelta.dy * .48).clamp(-34, 34),
      );
    });
  }

  void _end(DragEndDetails _) {
    if (!_active) return;
    widget.controller.endDrag();
    setState(() {
      _active = false;
      _indicator = Offset.zero;
      _pointerDelta = Offset.zero;
      _delta = Offset.zero;
      _lockedAxis = null;
    });
  }
}

final class _PadPainter extends CustomPainter {
  const _PadPainter({
    required this.gridColor,
    required this.axisColor,
    required this.accent,
    required this.indicator,
    required this.active,
  });
  final Color gridColor;
  final Color axisColor;
  final Color accent;
  final Offset indicator;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = gridColor.withValues(alpha: .38)
      ..strokeWidth = .7;
    final axis = Paint()
      ..color = axisColor.withValues(alpha: .56)
      ..strokeWidth = 1.1;
    for (var x = 24.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 24.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final center = Offset(size.width / 2, size.height / 2);
    final rings = Paint()
      ..color = axisColor.withValues(alpha: .14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    for (final radius in [15.0, 31.0]) {
      canvas.drawCircle(center, radius, rings);
    }
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), axis);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), axis);
    final point = center + indicator;
    if (active) {
      canvas.drawLine(
        center,
        point,
        Paint()
          ..color = accent.withValues(alpha: .74)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        point,
        11,
        Paint()..color = accent.withValues(alpha: .1),
      );
    }
    canvas.drawCircle(
      center,
      3,
      Paint()
        ..color = Color.lerp(axisColor, Colors.white, .5)!
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      point,
      6.5,
      Paint()..color = active ? accent : Color.lerp(axisColor, accent, .4)!,
    );
    canvas.drawCircle(
      point,
      6.5,
      Paint()
        ..color = Colors.white.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_PadPainter old) =>
      old.gridColor != gridColor ||
      old.axisColor != axisColor ||
      old.accent != accent ||
      old.indicator != indicator ||
      old.active != active;
}

final class _DeltaValue extends StatelessWidget {
  const _DeltaValue({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final String value;
  final EditorPanelColors colors;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: TextStyle(
          color: colors.muted,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(width: 3),
      Text(
        value,
        style: TextStyle(
          color: colors.text,
          fontSize: 10,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}

final class EditorMoveModeToggle extends StatelessWidget {
  const EditorMoveModeToggle({
    required this.padMode,
    required this.onChanged,
    super.key,
  });
  final bool padMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    return Container(
      height: 30,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.control,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (label, pad) in [('Flechas', false), ('Pad', true)])
            GestureDetector(
              key: Key('movement-${pad ? 'pad' : 'arrows'}-mode'),
              onTap: () => onChanged(pad),
              child: AnimatedContainer(
                duration: EditorShellStyle.quickMotion(context),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: padMode == pad
                      ? colors.muted.withValues(alpha: .3)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: padMode == pad ? colors.text : colors.muted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
