import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/model/vectory_document.dart';
import 'editor_shell_style.dart';

/// Local Lab tool/alignment vectors and Lucide UI assets, with semantic tint.
enum EditorGlyph {
  rectangle('square'),
  borderSides('scan'),
  borderInside('border-inside'),
  borderCenter('border-center'),
  borderOutside('border-outside'),
  capFlat('border-cap-flat'),
  capRound('border-cap-round'),
  text('type'),
  image('image'),
  group('folder'),
  plus('plus'),
  more('ellipsis'),
  chevron('chevron-right'),
  delete('trash'),
  extract('folder-up'),
  move('tool-move'),
  size('tool-size'),
  style('tool-style'),
  vector('tool-vector'),
  layers('tool-layers'),
  home('lucide-house'),
  project('lucide-box'),
  dashboard('lucide-layout-dashboard'),
  template('lucide-file-box'),
  component('lucide-blocks'),
  trash('lucide-trash'),
  settings('lucide-settings'),
  grid('lucide-grid-2x2'),
  list('lucide-list'),
  search('lucide-search'),
  sort('lucide-arrow-down-up'),
  cursor('mouse-pointer-2'),
  link('link'),
  unlink('unlink'),
  radius('radius'),
  alignLeft('align-left'),
  alignCenterX('align-center-horizontal'),
  alignRight('align-right'),
  alignTop('align-top'),
  alignCenterY('align-center-vertical'),
  alignBottom('align-bottom'),
  distributeX('distribute-horizontal'),
  distributeY('distribute-vertical'),
  up('arrow-up'),
  upRight('arrow-up-right'),
  right('arrow-right'),
  downRight('arrow-down-right'),
  down('arrow-down'),
  downLeft('arrow-down-left'),
  left('arrow-left'),
  upLeft('arrow-up-left');

  const EditorGlyph(this.assetName);
  final String assetName;
}

final class EditorIcon extends StatelessWidget {
  const EditorIcon(this.glyph, {this.size = 20, this.color, super.key});

  final EditorGlyph glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Center(
      child: glyph == EditorGlyph.image
          ? Icon(
              Icons.image_outlined,
              size: size,
              color: color ?? EditorShellStyle.colorsOf(context).muted,
            )
          : SvgPicture.asset(
              'assets/icons/${glyph.assetName}.svg',
              width: size,
              height: size,
              excludeFromSemantics: true,
              colorFilter: ColorFilter.mode(
                color ?? EditorShellStyle.colorsOf(context).muted,
                BlendMode.srcIn,
              ),
            ),
    ),
  );
}

EditorGlyph nodeGlyph(DocumentNode node) => switch (node) {
  ImageNode() => EditorGlyph.image,
  ShapeNode() => EditorGlyph.vector,
  RectangleNode() => EditorGlyph.rectangle,
  TextNode() => EditorGlyph.text,
  GroupNode() => EditorGlyph.group,
};

String nodeTypeLabel(DocumentNode node) => switch (node) {
  ImageNode() => 'Imagen',
  ShapeNode() => shapeLabel(node.kind),
  RectangleNode() => 'Rectángulo',
  TextNode() => 'Texto',
  GroupNode() => 'Grupo',
};

String shapeLabel(ShapeKind kind) => switch (kind) {
  ShapeKind.rectangle => 'Rectángulo',
  ShapeKind.ellipse => 'Elipse',
  ShapeKind.triangle => 'Triángulo',
  ShapeKind.star => 'Estrella',
};

/// Same filled, softened shape marks as the Lab creation menu.
final class EditorShapeGlyph extends StatelessWidget {
  const EditorShapeGlyph(this.kind, {this.size = 19, super.key});
  final ShapeKind kind;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ShapeGlyphPainter(kind, EditorShellStyle.colorsOf(context).muted),
  );
}

final class _ShapeGlyphPainter extends CustomPainter {
  const _ShapeGlyphPainter(this.kind, this.color);
  final ShapeKind kind;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(2);
    final paint = Paint()..color = color;
    if (kind == ShapeKind.rectangle) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bounds, Radius.circular(size.width * .22)),
        paint,
      );
    } else if (kind == ShapeKind.ellipse) {
      canvas.drawOval(bounds, paint);
    } else {
      final shape = ShapeNode(
        id: 'glyph',
        name: '',
        position: const Vec2(0, 0),
        size: const Size2(1, 1),
        kind: kind,
        fill: const ArgbColor(0),
      );
      final points = shape.vertices;
      final path = Path()
        ..moveTo(
          bounds.left + points.first.x * bounds.width,
          bounds.top + points.first.y * bounds.height,
        );
      for (final p in points.skip(1)) {
        path.lineTo(
          bounds.left + p.x * bounds.width,
          bounds.top + p.y * bounds.height,
        );
      }
      path.close();
      canvas.drawPath(path, paint);
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ShapeGlyphPainter old) =>
      old.kind != kind || old.color != color;
}
