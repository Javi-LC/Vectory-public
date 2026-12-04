import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';

import 'editor_icons.dart';
import 'editor_shell_style.dart';

/// External labels use one shared column and the normal label separation.
final class EditorPropertyRow extends StatelessWidget {
  const EditorPropertyRow({
    required this.label,
    required this.child,
    this.labelWidth = EditorControlStyle.propertyLabelWidth,
    super.key,
  });
  final String label;
  final Widget child;
  final double labelWidth;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: labelWidth,
        child: Text(
          label,
          style: TextStyle(
            fontSize: EditorControlStyle.fontSize,
            color: EditorShellStyle.colorsOf(context).muted,
          ),
        ),
      ),
      const SizedBox(width: EditorControlStyle.labelGap),
      Expanded(child: child),
    ],
  );
}

/// Values remain on the left. Controls share either half the row or button slots.
final class EditorControlRow extends StatelessWidget {
  const EditorControlRow({
    required this.value,
    required this.control,
    this.controlSlots,
    super.key,
  });
  final Widget value, control;
  final int? controlSlots;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: value),
      const SizedBox(width: EditorControlStyle.rowGap),
      if (controlSlots case final slots?)
        SizedBox(
          width: EditorControlStyle.groupWidthOf(context, slots),
          child: control,
        )
      else
        Expanded(child: control),
    ],
  );
}

final class EditorPresetRow extends StatelessWidget {
  const EditorPresetRow({required this.children, super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: EditorControlStyle.smallGap),
        Expanded(child: children[i]),
      ],
    ],
  );
}

final class EditorPresetButton extends StatelessWidget {
  const EditorPresetButton({
    required this.label,
    required this.child,
    required this.onPressed,
    this.selected = false,
    super.key,
  });
  final String label;
  final Widget child;
  final bool selected;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    return Semantics(
      selected: selected,
      child: Tooltip(
        message: label,
        child: TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size(
              0,
              EditorControlStyle.touchOf(context)
                  ? EditorControlStyle.touchButtonExtent
                  : EditorControlStyle.presetHeight,
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: selected
                ? accent.withValues(alpha: .18)
                : colors.control,
            foregroundColor: selected ? accent : colors.muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                EditorControlStyle.buttonRadius,
              ),
            ),
          ),
          onPressed: onPressed,
          child: Semantics(label: label, child: child),
        ),
      ),
    );
  }
}

/// Shared numeric slider: compact thumb, keyboard, semantics and claimed wheel.
final class EditorControlSlider extends StatelessWidget {
  const EditorControlSlider({
    required this.value,
    required this.label,
    required this.onChanged,
    this.minimum = 0,
    this.maximum = 100,
    this.scrollStep = 1,
    super.key,
  });
  final double value, minimum, maximum, scrollStep;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerSignal: (event) {
      if (event is PointerScrollEvent) {
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          onChanged(
            (value -
                    event.scrollDelta.dy /
                        EditorControlStyle.scrollPixelsPerStep *
                        scrollStep)
                .clamp(minimum, maximum)
                .toDouble(),
          );
        });
      }
    },
    child: Semantics(
      label: label,
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: EditorControlStyle.sliderTrackHeight,
          thumbShape: const RoundSliderThumbShape(
            enabledThumbRadius: EditorControlStyle.sliderThumbRadius,
          ),
          overlayShape: const RoundSliderOverlayShape(
            overlayRadius: EditorControlStyle.sliderOverlayRadius,
          ),
        ),
        child: Slider(
          value: value.clamp(minimum, maximum),
          label: '$label ${value.toStringAsFixed(1)}',
          min: minimum,
          max: maximum,
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

final class EditorPanelHeader extends StatelessWidget {
  const EditorPanelHeader({
    required this.title,
    this.icon,
    this.trailing,
    super.key,
  });

  final String title;
  final EditorGlyph? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          if (icon case final glyph?) ...[
            EditorIcon(glyph, size: 18),
            const SizedBox(width: 11),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.text,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

final class EditorPanelIconButton extends StatelessWidget {
  const EditorPanelIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    super.key,
  });

  final EditorGlyph icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final accent = Theme.of(context).colorScheme.primary;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      isSelected: selected,
      constraints: BoxConstraints.tightFor(
        width: EditorControlStyle.buttonExtentOf(context),
        height: EditorControlStyle.buttonExtentOf(context),
      ),
      padding: const EdgeInsets.all(10),
      style: IconButton.styleFrom(
        minimumSize: Size.square(EditorControlStyle.buttonExtentOf(context)),
        maximumSize: Size.square(EditorControlStyle.buttonExtentOf(context)),
        fixedSize: Size.square(EditorControlStyle.buttonExtentOf(context)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: selected ? accent.withValues(alpha: .13) : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditorControlStyle.buttonRadius),
        ),
      ),
      icon: EditorIcon(icon, size: 18, color: selected ? accent : colors.muted),
    );
  }
}

final class EditorSectionTitle extends StatelessWidget {
  const EditorSectionTitle(this.title, {this.trailing, super.key});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            color: EditorShellStyle.colorsOf(context).text,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      ?trailing,
    ],
  );
}

/// Stable field state across document previews. Commits on submit/focus loss;
/// external updates sync only when the user has no uncommitted input.
final class EditorValueField extends StatefulWidget {
  const EditorValueField({
    required this.label,
    required this.value,
    required this.onCommit,
    this.suffix,
    this.displayLabel,
    this.leading,
    this.keyboardType = TextInputType.text,
    this.multiline = false,
    this.enabled = true,
    this.labelOnRight = false,
    this.labelSpacing = EditorControlStyle.labelGap,
    this.compact = false,
    this.squareCorners = false,
    this.wheelStep,
    this.onScrubStart,
    this.onScrubUpdate,
    this.onScrubEnd,
    this.onScrubCancel,
    this.onFieldFocus,
    this.inputFormatters,
    this.normalizeInput,
    this.onChanged,
    super.key,
  });

  final String label;
  final String value;
  final bool Function(String value) onCommit;
  final String? suffix;
  final String? displayLabel;
  final Widget? leading;
  final TextInputType keyboardType;
  final bool multiline;
  final bool enabled;
  final bool labelOnRight;
  final double labelSpacing;
  final bool compact;
  final bool squareCorners;
  final double Function(double? current, double step)? wheelStep;
  final bool Function()? onScrubStart;
  final ValueChanged<double>? onScrubUpdate;
  final VoidCallback? onScrubEnd;
  final VoidCallback? onScrubCancel;
  final VoidCallback? onFieldFocus;
  final List<TextInputFormatter>? inputFormatters;
  final String Function(String input)? normalizeInput;
  final ValueChanged<String>? onChanged;

  @override
  State<EditorValueField> createState() => _EditorValueFieldState();
}

final class _EditorValueFieldState extends State<EditorValueField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value,
  );
  late final FocusNode _focus = FocusNode()..addListener(_focusChanged);
  late String _lastCommitted = widget.value;
  double? _scrubValue;
  final _scrubFocus = FocusNode(skipTraversal: true);

  @override
  void didUpdateWidget(EditorValueField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value &&
        (!_focus.hasFocus || _text.text == _lastCommitted)) {
      _text.text = widget.value;
      _lastCommitted = widget.value;
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_focusChanged)
      ..dispose();
    _text.dispose();
    _scrubFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    final field = TextField(
      controller: _text,
      focusNode: _focus,
      enabled: widget.enabled,
      keyboardType: widget.multiline ? TextInputType.multiline : widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      textInputAction: widget.multiline
          ? TextInputAction.newline
          : TextInputAction.done,
      minLines: widget.multiline ? 3 : 1,
      maxLines: widget.multiline ? 5 : 1,
      onSubmitted: (_) => _commit(),
      onChanged: widget.onChanged,
      onTapOutside: (_) => _focus.unfocus(),
      style: TextStyle(
        color: colors.text,
        fontFeatures: widget.keyboardType == TextInputType.text
            ? null
            : const [FontFeature.tabularFigures()],
        fontSize: widget.compact
            ? EditorControlStyle.compactFontSize
            : EditorControlStyle.fontSize,
        height: 1.4,
        fontWeight: widget.labelOnRight ? FontWeight.w600 : FontWeight.w400,
      ),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(vertical: widget.compact ? 6 : 11),
        hintText: widget.multiline ? 'Escribe aquí…' : null,
      ),
    );
    return Semantics(
      label: widget.label,
      child: Focus(
        focusNode: _scrubFocus,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            if (_scrubValue != null) {
              _scrubValue = null;
              widget.onScrubCancel?.call();
              return KeyEventResult.handled;
            }
            _text.text = widget.value;
            _lastCommitted = widget.value;
            _focus.unfocus();
            return KeyEventResult.handled;
          }
          if ((event is KeyDownEvent || event is KeyRepeatEvent) &&
              _focus.hasFocus &&
              _isNumeric &&
              (event.logicalKey == LogicalKeyboardKey.arrowUp ||
                  event.logicalKey == LogicalKeyboardKey.arrowDown)) {
            _increment(event.logicalKey == LogicalKeyboardKey.arrowUp ? 1 : -1);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Listener(
          onPointerSignal: _onPointerSignal,
          child: AnimatedContainer(
            duration: EditorShellStyle.quickMotion(context),
            constraints: BoxConstraints(
              minHeight: widget.compact
                  ? EditorControlStyle.compactFieldHeight
                  : widget.labelOnRight
                  ? EditorControlStyle.inlineFieldHeight
                  : EditorControlStyle.fieldHeight,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact
                  ? EditorControlStyle.smallGap
                  : EditorControlStyle.labelGap,
            ),
            decoration: BoxDecoration(
              color: colors.control,
              borderRadius: widget.squareCorners
                  ? BorderRadius.zero
                  : BorderRadius.circular(EditorControlStyle.fieldRadius),
              border: Border.all(
                color: _focus.hasFocus
                    ? Theme.of(context).colorScheme.primary
                          .withValues(alpha: .6)
                    : Colors.transparent,
              ),
            ),
            child: widget.multiline
                ? field
                : Row(
                    children: [
                      if (widget.leading != null) ...[
                        widget.leading!,
                        const SizedBox(width: 10),
                      ] else if (!widget.labelOnRight) ...[
                        ExcludeSemantics(child: _label(colors)),
                        const SizedBox(width: 12),
                      ],
                      Expanded(child: field),
                      if (widget.labelOnRight &&
                          (widget.displayLabel ?? widget.label).isNotEmpty) ...[
                        SizedBox(width: widget.labelSpacing),
                        _label(colors),
                      ],
                      if (widget.suffix case final suffix?) ...[
                        SizedBox(width: widget.labelSpacing),
                        Text(
                          suffix,
                          style: TextStyle(color: colors.muted, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  bool get _isNumeric =>
      widget.enabled &&
      !widget.multiline &&
      widget.keyboardType != TextInputType.text;

  double get _step => HardwareKeyboard.instance.isShiftPressed
      ? 10
      : HardwareKeyboard.instance.isAltPressed
      ? .1
      : 1;

  Widget _label(EditorPanelColors colors) {
    final label = Text(
      widget.displayLabel ?? widget.label,
      style: TextStyle(
        color: colors.muted,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
    );
    if (widget.onScrubStart == null || !widget.enabled) return label;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _commit();
          final value = double.tryParse(_text.text.replaceAll(',', '.'));
          if (value == null || !value.isFinite || !widget.onScrubStart!()) {
            return;
          }
          _scrubValue = value;
          _scrubFocus.requestFocus();
        },
        onHorizontalDragUpdate: (details) {
          final previous = _scrubValue;
          if (previous == null) return;
          final value = previous + details.delta.dx * _step;
          _scrubValue = value;
          widget.onScrubUpdate?.call(value);
        },
        onHorizontalDragEnd: (_) {
          if (_scrubValue == null) return;
          _scrubValue = null;
          widget.onScrubEnd?.call();
        },
        onHorizontalDragCancel: () {
          if (_scrubValue == null) return;
          _scrubValue = null;
          widget.onScrubCancel?.call();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
          child: label,
        ),
      ),
    );
  }

  void _focusChanged() {
    if (_focus.hasFocus) {
      widget.onFieldFocus?.call();
    } else {
      _commit();
    }
    if (mounted) setState(() {});
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_focus.hasFocus || !_isNumeric) return;
    final direction = event.scrollDelta.dy.sign;
    if (direction == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _increment(-direction),
    );
  }

  void _increment(double direction) {
    final input = _text.text.trim().replaceAll(',', '.');
    final current = double.tryParse(input);
    if ((input.isNotEmpty && current == null) ||
        (current != null && !current.isFinite)) {
      return;
    }
    final step = widget.wheelStep;
    if (step == null && current == null) return;
    final next = step == null
        ? current! + direction * _step
        : step(current, direction * _step);
    final text = next == next.roundToDouble()
        ? next.toInt().toString()
        : next
              .toStringAsFixed(2)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _commit();
  }

  void _commit() {
    if (!widget.enabled || _text.text == _lastCommitted) return;
    final value = widget.normalizeInput?.call(_text.text) ?? _text.text;
    _lastCommitted = value;
    if (!widget.onCommit(value)) {
      _text.text = widget.value;
      _lastCommitted = widget.value;
    } else if (_text.text != value) {
      _text.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }
}

final class EditorEmptyState extends StatelessWidget {
  const EditorEmptyState({
    required this.icon,
    required this.title,
    required this.description,
    super.key,
  });

  final EditorGlyph icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final colors = EditorShellStyle.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EditorIcon(icon, size: 25),
          const SizedBox(height: 13),
          Text(title, style: TextStyle(color: colors.text, fontSize: 13)),
          const SizedBox(height: 7),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.muted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}
