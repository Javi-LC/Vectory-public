import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'design/ui_lab_design.dart';

class MobileMovePanel extends StatelessWidget {
  const MobileMovePanel({
    super.key,
    required this.x,
    required this.y,
    required this.mode,
    required this.sensitivity,
    required this.reference,
    required this.onPositionChanged,
    required this.onModeChanged,
    required this.onReferenceChanged,
    required this.onSensitivityChanged,
    required this.onMove,
    required this.onAlign,
  });

  final double x;
  final double y;
  final int mode;
  final double sensitivity;
  final String reference;
  final void Function(double x, double y) onPositionChanged;
  final ValueChanged<int> onModeChanged;
  final ValueChanged<String> onReferenceChanged;
  final ValueChanged<double> onSensitivityChanged;
  final void Function(double dx, double dy) onMove;
  final ValueChanged<int> onAlign;

  Future<void> _editCoordinates(BuildContext context) async {
    final xController = TextEditingController(text: x.toStringAsFixed(1));
    final yController = TextEditingController(text: y.toStringAsFixed(1));
    final result = await showDialog<(double, double)>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xff242427),
        title: const Text('Coordenadas'),
        content: Row(
          children: [
            Expanded(
              child: _DialogNumberField(label: 'X', controller: xController),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DialogNumberField(label: 'Y', controller: yController),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final nextX = double.tryParse(
                xController.text.replaceAll(',', '.'),
              );
              final nextY = double.tryParse(
                yController.text.replaceAll(',', '.'),
              );
              if (nextX != null && nextY != null) {
                Navigator.pop(context, (nextX, nextY));
              }
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    xController.dispose();
    yController.dispose();
    if (result != null) onPositionChanged(result.$1, result.$2);
  }

  Future<void> _editSensitivity(BuildContext context) async {
    final controller = TextEditingController(
      text: sensitivity.round().toString(),
    );
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xff242427),
        title: const Text('Sensibilidad personalizada'),
        content: _DialogNumberField(label: 'px', controller: controller),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(
                controller.text.replaceAll(',', '.'),
              );
              if (value != null) Navigator.pop(context, value.clamp(1, 250));
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null) onSensitivityChanged(result);
  }

  Future<void> _showSensitivityMenu(BuildContext context) async {
    var draft = sensitivity.clamp(1, 250).toDouble();
    final controller = TextEditingController(text: _formatSensitivity(draft));
    await showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setMenuState) => Dialog(
          alignment: Alignment.center,
          backgroundColor: context.uiColors.menu,
          insetPadding: const EdgeInsets.symmetric(horizontal: 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: context.uiColors.menuBorder),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sensibilidad base',
                    style: TextStyle(
                      color: Color(0xffededf0),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SliderTheme(
                          data: _sensitivitySliderTheme(context),
                          child: Slider(
                            value: draft,
                            min: 1,
                            max: 250,
                            onChanged: (value) {
                              setMenuState(() => draft = value);
                              controller.text = _formatSensitivity(value);
                              onSensitivityChanged(value);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      SizedBox(
                        width: 67,
                        height: 38,
                        child: TextField(
                          controller: controller,
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            suffixText: 'px',
                            contentPadding: EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onSubmitted: (text) {
                            final value = double.tryParse(
                              text.replaceAll(',', '.'),
                            );
                            if (value == null) return;
                            final next = value.clamp(1, 250).toDouble();
                            setMenuState(() => draft = next);
                            controller.text = _formatSensitivity(next);
                            onSensitivityChanged(next);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    controller.dispose();
  }

  static String _formatSensitivity(double value) =>
      value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);

  SliderThemeData _sensitivitySliderTheme(BuildContext context) =>
      SliderTheme.of(context).copyWith(
        trackHeight: 2.5,
        activeTrackColor: context.uiColors.accent,
        inactiveTrackColor: const Color(0xff3a3a3f),
        thumbColor: context.uiColors.accentSoft,
        overlayColor: context.uiColors.accent.withValues(alpha: .13),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('mobile-move'),
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final toolWidth = (constraints.maxWidth * .78).clamp(248.0, 580.0);
          return Center(
            child: SizedBox(
              key: const ValueKey('floating-move-tool'),
              width: toolWidth,
              height: constraints.maxHeight,
              child: Column(
                children: [
                  _MoveModeSelector(
                    selected: mode,
                    onSelected: onModeChanged,
                    onLongPress: () => _showSensitivityMenu(context),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: SizedBox.expand(
                        key: ValueKey('move-mode-frame-$mode'),
                        child: switch (mode) {
                          0 => _TouchPad(
                            key: const ValueKey('move-mode-pad'),
                            sensitivity: sensitivity,
                            onMove: onMove,
                          ),
                          1 => _ArrowSurface(
                            key: const ValueKey('move-mode-arrows'),
                            sensitivity: sensitivity,
                            onMove: onMove,
                          ),
                          2 => _CoordinateRulers(
                            key: const ValueKey('move-mode-coordinates'),
                            x: x,
                            y: y,
                            sensitivity: sensitivity,
                            onMove: onMove,
                            onEdit: () => _editCoordinates(context),
                          ),
                          _ => _RelativeControls(
                            key: const ValueKey('move-mode-relative'),
                            reference: reference,
                            onReferenceChanged: onReferenceChanged,
                            onAlign: onAlign,
                          ),
                        },
                      ),
                    ),
                  ),
                  if (mode != 3) ...[
                    const SizedBox(height: 7),
                    _SensitivityBar(
                      value: sensitivity,
                      onChanged: onSensitivityChanged,
                      onEdit: () => _editSensitivity(context),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MoveModeSelector extends StatelessWidget {
  const _MoveModeSelector({
    required this.selected,
    required this.onSelected,
    required this.onLongPress,
  });

  final int selected;
  final ValueChanged<int> onSelected;
  final VoidCallback onLongPress;

  static const _icons = [
    Icons.touch_app_rounded,
    Icons.open_with_rounded,
    Icons.tune_rounded,
    Icons.align_horizontal_left_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('move-mode-selector'),
      behavior: HitTestBehavior.opaque,
      onLongPress: onLongPress,
      child: Container(
        height: 43,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xff222225),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < _icons.length; index++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _MoveModeOption(
                    key: ValueKey('move-mode-$index'),
                    icon: _icons[index],
                    selected: selected == index,
                    onTap: () => onSelected(index),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MoveModeOption extends StatefulWidget {
  const _MoveModeOption({
    super.key,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_MoveModeOption> createState() => _MoveModeOptionState();
}

class _MoveModeOptionState extends State<_MoveModeOption> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final background = widget.selected
        ? (_hovered ? const Color(0xff37373c) : const Color(0xff303034))
        : (_hovered ? const Color(0xff2a2a2e) : Colors.transparent);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? .97 : 1,
          duration: context.uiQuickMotion,
          child: AnimatedContainer(
            duration: context.uiQuickMotion,
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(8),
              border: widget.selected
                  ? Border.all(color: const Color(0xff414147))
                  : null,
            ),
            child: Icon(
              widget.icon,
              size: 20,
              color: widget.selected
                  ? context.uiColors.accentSoft
                  : const Color(0xffaaaab3),
            ),
          ),
        ),
      ),
    );
  }
}

class _SensitivityBar extends StatelessWidget {
  const _SensitivityBar({
    required this.value,
    required this.onChanged,
    required this.onEdit,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    const labelWidth = 46.0;
    return SizedBox(
      key: const ValueKey('sensitivity-bar'),
      height: 26,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final normalized = ((value.clamp(1, 250) - 1) / 249).toDouble();
          final left = normalized * (constraints.maxWidth - labelWidth);

          void update(Offset globalPosition) {
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final local = box.globalToLocal(globalPosition);
            final ratio = (local.dx / constraints.maxWidth).clamp(0.0, 1.0);
            onChanged(1 + ratio * 249);
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => update(details.globalPosition),
            onHorizontalDragUpdate: (details) => update(details.globalPosition),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Positioned(
                  left: 4,
                  right: 4,
                  top: 12,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      gradient: LinearGradient(
                        stops: [normalized, normalized],
                        colors: [
                          context.uiColors.accent,
                          const Color(0xff39393e),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 45),
                  curve: Curves.easeOut,
                  left: left,
                  top: 2,
                  width: labelWidth,
                  height: 22,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onDoubleTap: onEdit,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xff2b2b30),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: const Color(0xff3d3d43)),
                        boxShadow: const [
                          BoxShadow(color: Color(0x66000000), blurRadius: 5),
                        ],
                      ),
                      child: Text(
                        '${MobileMovePanel._formatSensitivity(value)} px',
                        style: const TextStyle(
                          color: Color(0xffd1d1d7),
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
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

class _CoordinateRulers extends StatelessWidget {
  const _CoordinateRulers({
    super.key,
    required this.x,
    required this.y,
    required this.sensitivity,
    required this.onMove,
    required this.onEdit,
  });

  final double x;
  final double y;
  final double sensitivity;
  final void Function(double dx, double dy) onMove;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('coordinate-fields'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _CoordinateRuler(
            rulerKey: const ValueKey('ruler-x'),
            value: x,
            label: 'X',
            onDelta: (delta) => onMove(delta * sensitivity, 0),
            onEdit: onEdit,
          ),
        ),
        const SizedBox(height: 7),
        Expanded(
          child: _CoordinateRuler(
            rulerKey: const ValueKey('ruler-y'),
            value: y,
            label: 'Y',
            onDelta: (delta) => onMove(0, delta * sensitivity),
            onEdit: onEdit,
          ),
        ),
      ],
    );
  }
}

class _CoordinateRuler extends StatelessWidget {
  const _CoordinateRuler({
    required this.rulerKey,
    required this.value,
    required this.label,
    required this.onDelta,
    required this.onEdit,
  });

  final Key rulerKey;
  final double value;
  final String label;
  final ValueChanged<double> onDelta;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        InfiniteRuler(key: rulerKey, axis: Axis.horizontal, onDelta: onDelta),
        Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 5, right: 24),
            child: _CoordinateBadge(value: value, label: label, onTap: onEdit),
          ),
        ),
      ],
    );
  }
}

class _RelativeControls extends StatelessWidget {
  const _RelativeControls({
    super.key,
    required this.reference,
    required this.onReferenceChanged,
    required this.onAlign,
  });

  final String reference;
  final ValueChanged<String> onReferenceChanged;
  final ValueChanged<int> onAlign;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('relative-controls-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xff222225),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xff343439)),
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(child: _RelativeAlignmentPad(onPressed: onAlign)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 74,
                  child: _DistributionPad(onPressed: onAlign),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _ReferenceSelector(value: reference, onChanged: onReferenceChanged),
        ],
      ),
    );
  }
}

class _RelativeAlignmentPad extends StatelessWidget {
  const _RelativeAlignmentPad({required this.onPressed});

  final ValueChanged<int> onPressed;

  static const _icons = [
    'align-left',
    'align-center-horizontal',
    'align-right',
    'align-top',
    'align-center-vertical',
    'align-bottom',
  ];

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff1c1c1f),
          border: Border.all(color: const Color(0xff39393e)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisExtent: constraints.maxHeight / 2,
            ),
            itemCount: _icons.length,
            itemBuilder: (context, index) => _RelativeIconButton(
              asset: _icons[index],
              border: Border(
                right: index % 3 < 2
                    ? const BorderSide(color: Color(0xff343439))
                    : BorderSide.none,
                bottom: index < 3
                    ? const BorderSide(color: Color(0xff343439))
                    : BorderSide.none,
              ),
              onTap: () => onPressed(index),
            ),
          ),
        ),
      ),
    );
  }
}

class _DistributionPad extends StatelessWidget {
  const _DistributionPad({required this.onPressed});

  final ValueChanged<int> onPressed;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff1c1c1f),
          border: Border.all(color: const Color(0xff39393e)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Expanded(
              child: _RelativeIconButton(
                asset: 'distribute-horizontal',
                border: const Border(
                  bottom: BorderSide(color: Color(0xff343439)),
                ),
                onTap: () => onPressed(6),
              ),
            ),
            Expanded(
              child: _RelativeIconButton(
                asset: 'distribute-vertical',
                border: const Border(),
                onTap: () => onPressed(7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RelativeIconButton extends StatefulWidget {
  const _RelativeIconButton({
    required this.asset,
    required this.border,
    required this.onTap,
  });

  final String asset;
  final Border border;
  final VoidCallback onTap;

  @override
  State<_RelativeIconButton> createState() => _RelativeIconButtonState();
}

class _RelativeIconButtonState extends State<_RelativeIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: _hovered ? const Color(0xff2d2d32) : Colors.transparent,
            border: widget.border,
          ),
          alignment: Alignment.center,
          child: SvgPicture.asset(
            'assets/icons/${widget.asset}.svg',
            width: 17,
            height: 17,
            colorFilter: const ColorFilter.mode(
              Color(0xffb6b6be),
              BlendMode.srcIn,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReferenceSelector extends StatelessWidget {
  const _ReferenceSelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  static const _values = ['Selección', 'Lienzo', 'Padre'];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xff1c1c1f),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xff39393e)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in _values)
            Expanded(
              child: _ReferenceSegment(
                label: option,
                selected: value == option,
                onTap: () => onChanged(option),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReferenceSegment extends StatefulWidget {
  const _ReferenceSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ReferenceSegment> createState() => _ReferenceSegmentState();
}

class _ReferenceSegmentState extends State<_ReferenceSegment> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.selected
                ? const Color(0xff35313d)
                : _hovered
                ? const Color(0xff29292d)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: 9,
                color: widget.selected
                    ? const Color(0xffc8b2f5)
                    : const Color(0xff9999a2),
                fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class InfiniteRuler extends StatefulWidget {
  const InfiniteRuler({super.key, required this.axis, required this.onDelta});

  final Axis axis;
  final ValueChanged<double> onDelta;

  @override
  State<InfiniteRuler> createState() => _InfiniteRulerState();
}

class _InfiniteRulerState extends State<InfiniteRuler>
    with SingleTickerProviderStateMixin {
  double _offset = 0;
  double _travel = 0;
  late final AnimationController _precisionController;

  @override
  void initState() {
    super.initState();
    _precisionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
    );
  }

  @override
  void dispose() {
    _precisionController.dispose();
    super.dispose();
  }

  void _move(DragUpdateDetails details) {
    final raw = widget.axis == Axis.horizontal
        ? details.delta.dx
        : details.delta.dy;
    var nextOffset = _offset + raw;
    while (nextOffset > 7) {
      nextOffset -= 14;
    }
    while (nextOffset < -7) {
      nextOffset += 14;
    }
    setState(() => _offset = nextOffset);
    _travel += raw;
    final precise = raw.abs() < 3.2;
    _precisionController.animateTo(precise ? 1 : 0, curve: Curves.easeOut);
    final crossedMarks = (_travel.abs() / 14).floor();
    if (crossedMarks == 0) return;
    final step = precise ? .1 : 1.0;
    widget.onDelta(crossedMarks * step * _travel.sign);
    _travel -= crossedMarks * 14 * _travel.sign;
  }

  void _endDrag([Object? _]) {
    _travel = 0;
    _precisionController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: widget.axis == Axis.horizontal ? _move : null,
      onHorizontalDragEnd: widget.axis == Axis.horizontal ? _endDrag : null,
      onHorizontalDragCancel: widget.axis == Axis.horizontal ? _endDrag : null,
      onVerticalDragUpdate: widget.axis == Axis.vertical ? _move : null,
      onVerticalDragEnd: widget.axis == Axis.vertical ? _endDrag : null,
      onVerticalDragCancel: widget.axis == Axis.vertical ? _endDrag : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff111113),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xff2d2d32)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AnimatedBuilder(
            animation: _precisionController,
            builder: (context, child) => CustomPaint(
              painter: _RulerPainter(
                axis: widget.axis,
                offset: _offset,
                precision: _precisionController.value,
                accent: context.uiColors.accent,
                canvasColor: context.uiColors.canvas,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter({
    required this.axis,
    required this.offset,
    required this.precision,
    required this.accent,
    required this.canvasColor,
  });

  final Axis axis;
  final double offset;
  final double precision;
  final Color accent;
  final Color canvasColor;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 14.0;
    const baseColor = Color(0xff505057);
    final activeColor = accent;
    if (axis == Axis.horizontal) {
      final centerX = size.width / 2;
      final count = (size.width / spacing).ceil() + 2;
      for (var index = -count; index <= count; index++) {
        final x = centerX + index * spacing + offset;
        if (x < 0 || x > size.width) continue;
        final influence = (1 - (x - centerX).abs() / spacing).clamp(0.0, 1.0);
        final length = 9 + influence * (size.height - 15);
        final paint = Paint()
          ..color = Color.lerp(baseColor, activeColor, influence)!
          ..strokeWidth = 1 + influence * 1.7
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(x, (size.height - length) / 2),
          Offset(x, (size.height + length) / 2),
          paint,
        );
      }
      if (precision > 0) {
        for (var index = -count; index < count; index++) {
          final x = centerX + (index + .5) * spacing + offset;
          if (x < 0 || x > size.width) continue;
          final influence = (1 - (x - centerX).abs() / spacing).clamp(0.0, 1.0);
          final length = precision * (5 + influence * 5);
          final paint = Paint()
            ..color = Color.lerp(
              baseColor.withValues(alpha: 0),
              accent.withValues(alpha: .75),
              precision * (.45 + influence * .35),
            )!
            ..strokeWidth = .8 + influence * .4
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            Offset(x, (size.height - length) / 2),
            Offset(x, (size.height + length) / 2),
            paint,
          );
        }
      }
      final fade = Paint()
        ..shader = LinearGradient(
          colors: [
            canvasColor,
            canvasColor.withValues(alpha: 0),
            canvasColor.withValues(alpha: 0),
            canvasColor,
          ],
          stops: [0, .13, .87, 1],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, fade);
    } else {
      final centerY = size.height / 2;
      final count = (size.height / spacing).ceil() + 2;
      for (var index = -count; index <= count; index++) {
        final y = centerY + index * spacing + offset;
        if (y < 0 || y > size.height) continue;
        final influence = (1 - (y - centerY).abs() / spacing).clamp(0.0, 1.0);
        final length = 9 + influence * (size.width - 15);
        final paint = Paint()
          ..color = Color.lerp(baseColor, activeColor, influence)!
          ..strokeWidth = 1 + influence * 1.7
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset((size.width - length) / 2, y),
          Offset((size.width + length) / 2, y),
          paint,
        );
      }
      if (precision > 0) {
        for (var index = -count; index < count; index++) {
          final y = centerY + (index + .5) * spacing + offset;
          if (y < 0 || y > size.height) continue;
          final influence = (1 - (y - centerY).abs() / spacing).clamp(0.0, 1.0);
          final length = precision * (5 + influence * 5);
          final paint = Paint()
            ..color = Color.lerp(
              baseColor.withValues(alpha: 0),
              accent.withValues(alpha: .75),
              precision * (.45 + influence * .35),
            )!
            ..strokeWidth = .8 + influence * .4
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            Offset((size.width - length) / 2, y),
            Offset((size.width + length) / 2, y),
            paint,
          );
        }
      }
      final fade = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            canvasColor,
            canvasColor.withValues(alpha: 0),
            canvasColor.withValues(alpha: 0),
            canvasColor,
          ],
          stops: [0, .13, .87, 1],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, fade);
    }
  }

  @override
  bool shouldRepaint(covariant _RulerPainter oldDelegate) =>
      axis != oldDelegate.axis ||
      offset != oldDelegate.offset ||
      precision != oldDelegate.precision ||
      accent != oldDelegate.accent ||
      canvasColor != oldDelegate.canvasColor;
}

class _TouchPad extends StatelessWidget {
  const _TouchPad({super.key, required this.sensitivity, required this.onMove});

  final double sensitivity;
  final void Function(double dx, double dy) onMove;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (details) => onMove(
        details.delta.dx * sensitivity * .08,
        details.delta.dy * sensitivity * .08,
      ),
      child: DecoratedBox(
        key: const ValueKey('touch-pad-surface'),
        decoration: BoxDecoration(
          color: const Color(0xff222225),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: const Color(0xff343439)),
        ),
        child: CustomPaint(painter: _PadGridPainter(context.uiColors.accent)),
      ),
    );
  }
}

class _PadGridPainter extends CustomPainter {
  const _PadGridPainter(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xff2e2e32)
      ..strokeWidth = 1;
    final axis = Paint()
      ..color = const Color(0xff514663)
      ..strokeWidth = 1;
    for (var x = 20.0; x < size.width; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 20.0; y < size.height; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      axis,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      axis,
    );
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      6,
      Paint()..color = accent,
    );
  }

  @override
  bool shouldRepaint(covariant _PadGridPainter oldDelegate) =>
      accent != oldDelegate.accent;
}

class _CoordinateBadge extends StatelessWidget {
  const _CoordinateBadge({
    required this.value,
    required this.label,
    required this.onTap,
  });

  final double value;
  final String label;
  final VoidCallback onTap;

  String get _formatted {
    final fixed = value.toStringAsFixed(3);
    final trimmed = fixed.replaceFirst(RegExp(r'\.?0+$'), '');
    return trimmed == '-0' ? '0' : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 110,
        height: 27,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              _formatted,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xffb9b9c1),
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xff6f6f78),
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrowSurface extends StatelessWidget {
  const _ArrowSurface({
    super.key,
    required this.sensitivity,
    required this.onMove,
  });

  final double sensitivity;
  final void Function(double dx, double dy) onMove;

  @override
  Widget build(BuildContext context) {
    const dividerColor = Color(0xff343439);
    const directions = <(String, double, double)>[
      ('↖', -1, -1),
      ('↑', 0, -1),
      ('↗', 1, -1),
      ('←', -1, 0),
      ('', 0, 0),
      ('→', 1, 0),
      ('↙', -1, 1),
      ('↓', 0, 1),
      ('↘', 1, 1),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xff222225),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: dividerColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisExtent: constraints.maxHeight / 3,
            ),
            itemCount: directions.length,
            itemBuilder: (context, index) {
              final direction = directions[index];
              return _DirectionButton(
                key: ValueKey('direction-button-$index'),
                label: direction.$1,
                center: index == 4,
                border: Border(
                  right: index % 3 < 2
                      ? const BorderSide(color: dividerColor)
                      : BorderSide.none,
                  bottom: index ~/ 3 < 2
                      ? const BorderSide(color: dividerColor)
                      : BorderSide.none,
                ),
                onTap: index == 4
                    ? null
                    : () => onMove(
                        direction.$2 * sensitivity,
                        direction.$3 * sensitivity,
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DirectionButton extends StatefulWidget {
  const _DirectionButton({
    super.key,
    required this.label,
    required this.center,
    required this.border,
    required this.onTap,
  });

  final String label;
  final bool center;
  final Border border;
  final VoidCallback? onTap;

  @override
  State<_DirectionButton> createState() => _DirectionButtonState();
}

class _DirectionButtonState extends State<_DirectionButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: interactive ? (_) => setState(() => _hovered = true) : null,
      onExit: interactive
          ? (_) => setState(() {
              _hovered = false;
              _pressed = false;
            })
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: interactive ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: interactive
            ? () => setState(() => _pressed = false)
            : null,
        onTapUp: interactive ? (_) => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _pressed
                ? const Color(0xff40364f)
                : _hovered
                ? const Color(0xff2e2e33)
                : Colors.transparent,
            border: widget.border,
          ),
          child: widget.center
              ? Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Color(0xff66666f),
                    shape: BoxShape.circle,
                  ),
                )
              : Text(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xffd7d7dc),
                    height: 1,
                  ),
                ),
        ),
      ),
    );
  }
}

class _DialogNumberField extends StatelessWidget {
  const _DialogNumberField({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]'))],
      decoration: InputDecoration(labelText: label),
    );
  }
}
