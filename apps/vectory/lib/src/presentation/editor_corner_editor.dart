import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/editor_controller.dart';
import '../core/model/vectory_document.dart';
import 'editor_icons.dart';
import 'editor_panel_controls.dart';
import 'editor_shell_style.dart';

/// Compact corner controls shared by the inspector and future shape editors.
final class EditorCornerEditor extends StatefulWidget {
  const EditorCornerEditor({
    required this.controller,
    required this.node,
    required this.activeCorner,
    required this.onCornerSelected,
    required this.expanded,
    required this.onExpandedChanged,
    super.key,
  });

  final EditorController controller;
  final RectangleNode node;
  final NodeCorner? activeCorner;
  final ValueChanged<NodeCorner?> onCornerSelected;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;

  @override
  State<EditorCornerEditor> createState() => _EditorCornerEditorState();
}

final class _EditorCornerEditorState extends State<EditorCornerEditor> {
  bool _linked = true;

  double get _maximum =>
      math.min(widget.node.size.width, widget.node.size.height) / 2;

  NodeCorner get _activeCorner => widget.activeCorner ?? NodeCorner.topLeft;

  @override
  void initState() {
    super.initState();
    _linked = widget.node.cornerRadii.isUniform;
  }

  @override
  void didUpdateWidget(EditorCornerEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.node.id != widget.node.id ||
        (oldWidget.node.cornerRadii.isUniform &&
            !widget.node.cornerRadii.isUniform)) {
      _linked = widget.node.cornerRadii.isUniform;
    }
  }

  @override
  Widget build(BuildContext context) {
    final radii = widget.node.cornerRadii;
    final maximum = _maximum;
    final activeValue = radii.at(_activeCorner);
    final colors = EditorShellStyle.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Radio', style: TextStyle(color: colors.muted, fontSize: 12)),
            const SizedBox(width: 8),
            Expanded(
              child: _radiusField(
                null,
                widget.node.cornerRadius,
                key: const Key('style-corner-radius-field'),
                blank: !radii.isUniform,
              ),
            ),
            IconButton(
              key: const Key('inspector-corner-mode'),
              tooltip: widget.expanded
                  ? 'Plegar editor de esquinas'
                  : 'Editar radios por esquina',
              isSelected: widget.expanded,
              onPressed: () => widget.onExpandedChanged(!widget.expanded),
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              padding: const EdgeInsets.all(7),
              icon: const EditorIcon(EditorGlyph.borderSides, size: 17),
            ),
          ],
        ),
        if (widget.expanded) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Radios por esquina',
                  style: TextStyle(color: colors.muted, fontSize: 11),
                ),
              ),
              IconButton(
                key: const Key('style-radius-individual'),
                tooltip: _linked ? 'Desvincular esquinas' : 'Vincular esquinas',
                isSelected: _linked,
                onPressed: () => setState(() => _linked = !_linked),
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                padding: const EdgeInsets.all(7),
                icon: EditorIcon(
                  _linked ? EditorGlyph.link : EditorGlyph.unlink,
                  size: 17,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _CornerPreview(
            radii: radii,
            maximum: maximum,
            aspectRatio: (widget.node.size.width / widget.node.size.height)
                .clamp(.75, 3.1),
            activeCorner: widget.activeCorner,
            onSelected: widget.onCornerSelected,
          ),
          const SizedBox(height: 10),
          for (final corners in const [
            [NodeCorner.topLeft, NodeCorner.topRight],
            [NodeCorner.bottomLeft, NodeCorner.bottomRight],
          ]) ...[
            Row(
              children: [
                for (var index = 0; index < corners.length; index++) ...[
                  if (index > 0) const SizedBox(width: 7),
                  Expanded(
                    child: _radiusField(
                      corners[index],
                      radii.at(corners[index]),
                      key: Key('inspector-corner-${corners[index].name}'),
                    ),
                  ),
                ],
              ],
            ),
            if (corners.first != NodeCorner.bottomLeft)
              const SizedBox(height: 7),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  _linked ? 'Todas las esquinas' : _cornerLabel(_activeCorner),
                  style: TextStyle(
                    color: EditorShellStyle.colorsOf(context).muted,
                    fontSize: 11,
                  ),
                ),
              ),
              Text(
                '${_format(activeValue)} px',
                style: TextStyle(
                  color: EditorShellStyle.colorsOf(context).text,
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                key: const Key('corner-radius-reset'),
                tooltip: 'Restablecer radios',
                onPressed: _reset,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: const EdgeInsets.all(7),
                icon: Icon(
                  Icons.restart_alt_rounded,
                  size: 16,
                  color: EditorShellStyle.colorsOf(context).muted,
                ),
              ),
            ],
          ),
          if (maximum > 0)
            Slider(
              key: const Key('corner-radius-slider'),
              value: activeValue.clamp(0, maximum),
              min: 0,
              max: maximum,
              onChangeStart: (_) => widget.controller.beginCornerRadiusEdit(),
              onChanged: (value) => _previewActive(value),
              onChangeEnd: (_) => widget.controller.endCornerRadiusEdit(),
            ),
        ],
      ],
    );
  }

  Widget _radiusField(
    NodeCorner? corner,
    double value, {
    required Key key,
    bool blank = false,
  }) => EditorValueField(
    key: key,
    label: corner == null ? 'Radio uniforme' : _cornerLabel(corner),
    displayLabel: corner == null ? '' : _cornerAbbreviation(corner),
    value: blank ? '' : _format(value),
    onFieldFocus: corner == null ? null : () => widget.onCornerSelected(corner),
    suffix: 'px',
    compact: true,
    labelOnRight: true,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      TextInputFormatter.withFunction(
        (previous, next) =>
            RegExp(r'^-?[0-9]*(?:[.,][0-9]*)?$').hasMatch(next.text)
            ? next
            : previous,
      ),
    ],
    normalizeInput: (source) {
      final parsed = double.tryParse(source.replaceAll(',', '.'));
      return parsed == null
          ? source
          : parsed
                .clamp(0, _maximum)
                .toStringAsFixed(1)
                .replaceFirst(RegExp(r'\.0$'), '');
    },
    wheelStep: (current, step) =>
        ((current ?? value) + step).clamp(0.0, _maximum),
    onCommit: (source) {
      final next = double.tryParse(source.replaceAll(',', '.'));
      if (next == null || !next.isFinite) return false;
      if (_linked || corner == null) {
        final applied = widget.controller.updateSelectedCornerRadius(
          next.clamp(0.0, _maximum),
        );
        if (applied && corner == null) {
          setState(() => _linked = true);
          widget.onCornerSelected(null);
        }
        return applied;
      }
      widget.onCornerSelected(corner);
      return widget.controller.updateSelectedCornerRadius(
        next.clamp(0.0, _maximum),
        corner: corner,
      );
    },
  );

  void _previewActive(double value) {
    final radii = widget.node.cornerRadii;
    final next = _linked
        ? CornerRadii.all(value)
        : radii.withCorner(_activeCorner, value);
    widget.controller.previewCornerRadii(next);
  }

  void _reset() {
    if (!widget.controller.beginCornerRadiusEdit()) return;
    widget.controller.previewCornerRadii(const CornerRadii.all(0));
    widget.controller.endCornerRadiusEdit();
    _linked = true;
    widget.onCornerSelected(null);
    setState(() {});
  }
}

final class _CornerPreview extends StatelessWidget {
  const _CornerPreview({
    required this.radii,
    required this.maximum,
    required this.aspectRatio,
    required this.activeCorner,
    required this.onSelected,
  });

  final CornerRadii radii;
  final double maximum;
  final double aspectRatio;
  final NodeCorner? activeCorner;
  final ValueChanged<NodeCorner?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 106,
    child: Center(
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final availableRadius = math.min(
              (width - 28) / 2,
              (height - 28) / 2,
            );
            final scale = maximum <= 0 ? 0.0 : availableRadius / maximum;
            final preview = CornerRadii(
              topLeft: radii.topLeft * scale,
              topRight: radii.topRight * scale,
              bottomRight: radii.bottomRight * scale,
              bottomLeft: radii.bottomLeft * scale,
            );
            final colors = EditorShellStyle.colorsOf(context);
            final accent = Theme.of(context).colorScheme.primary;
            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CornerPreviewPainter(
                      preview,
                      colors.border,
                      colors.control,
                    ),
                  ),
                ),
                for (final corner in NodeCorner.values)
                  Positioned(
                    left: switch (corner) {
                      NodeCorner.topLeft || NodeCorner.bottomLeft => 0,
                      _ => null,
                    },
                    right: switch (corner) {
                      NodeCorner.topRight || NodeCorner.bottomRight => 0,
                      _ => null,
                    },
                    top: switch (corner) {
                      NodeCorner.topLeft || NodeCorner.topRight => 0,
                      _ => null,
                    },
                    bottom: switch (corner) {
                      NodeCorner.bottomLeft || NodeCorner.bottomRight => 0,
                      _ => null,
                    },
                    width: 34,
                    height: 34,
                    child: Tooltip(
                      message: _cornerLabel(corner),
                      child: InkResponse(
                        radius: 18,
                        onTap: () =>
                            onSelected(activeCorner == corner ? null : corner),
                        child: Center(
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: activeCorner == corner
                                  ? accent
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: accent,
                                width: activeCorner == corner ? 2 : 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(
                                    alpha: activeCorner == corner ? .28 : .12,
                                  ),
                                  blurRadius: 5,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

final class _CornerPreviewPainter extends CustomPainter {
  const _CornerPreviewPainter(this.radii, this.border, this.fill);

  final CornerRadii radii;
  final Color border;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 14.0;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final path = Path()
      ..moveTo(rect.left + radii.topLeft, rect.top)
      ..lineTo(rect.right - radii.topRight, rect.top)
      ..quadraticBezierTo(
        rect.right,
        rect.top,
        rect.right,
        rect.top + radii.topRight,
      )
      ..lineTo(rect.right, rect.bottom - radii.bottomRight)
      ..quadraticBezierTo(
        rect.right,
        rect.bottom,
        rect.right - radii.bottomRight,
        rect.bottom,
      )
      ..lineTo(rect.left + radii.bottomLeft, rect.bottom)
      ..quadraticBezierTo(
        rect.left,
        rect.bottom,
        rect.left,
        rect.bottom - radii.bottomLeft,
      )
      ..lineTo(rect.left, rect.top + radii.topLeft)
      ..quadraticBezierTo(
        rect.left,
        rect.top,
        rect.left + radii.topLeft,
        rect.top,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final guide = Paint()
      ..color = border.withValues(alpha: .55)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(size.width / 2, inset),
      Offset(size.width / 2, size.height - inset),
      guide,
    );
    canvas.drawLine(
      Offset(inset, size.height / 2),
      Offset(size.width - inset, size.height / 2),
      guide,
    );
  }

  @override
  bool shouldRepaint(_CornerPreviewPainter oldDelegate) =>
      oldDelegate.radii != radii ||
      oldDelegate.border != border ||
      oldDelegate.fill != fill;
}

String _cornerLabel(NodeCorner corner) => switch (corner) {
  NodeCorner.topLeft => 'Superior izquierda',
  NodeCorner.topRight => 'Superior derecha',
  NodeCorner.bottomRight => 'Inferior derecha',
  NodeCorner.bottomLeft => 'Inferior izquierda',
};

String _cornerAbbreviation(NodeCorner corner) => switch (corner) {
  NodeCorner.topLeft => 'SI',
  NodeCorner.topRight => 'SD',
  NodeCorner.bottomRight => 'ID',
  NodeCorner.bottomLeft => 'II',
};

String _format(double value) =>
    value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
