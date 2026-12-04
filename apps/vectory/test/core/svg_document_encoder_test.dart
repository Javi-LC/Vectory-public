import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';

void main() {
  test('encodes dimensions, escaping, opacity, and layer order', () {
    final artboard = Artboard(
      id: 'artboard',
      name: 'Export',
      size: const Size2(320, 180),
      background: const ArgbColor(0xffffffff),
      nodes: const [
        RectangleNode(
          id: 'bottom-layer',
          name: 'Bottom',
          position: Vec2(10, 20),
          size: Size2(100, 80),
          fill: ArgbColor(0x80112233),
          cornerRadii: CornerRadii.all(12),
        ),
        TextNode(
          id: 'top"',
          name: 'Top',
          position: Vec2(25, 30),
          size: Size2(200, 40),
          text: 'Vectory <canvas> & texto',
          color: ArgbColor(0xff445566),
          fontSize: 24,
        ),
      ],
    );

    final svg = const SvgDocumentEncoder().encode(artboard);

    expect(svg, contains('width="320" height="180"'));
    expect(svg, contains('fill="#112233" fill-opacity="0.502"'));
    expect(svg, contains('id="top&quot;"'));
    expect(svg, contains('Vectory &lt;canvas&gt; &amp; texto'));
    expect(svg.indexOf('bottom-layer'), lessThan(svg.indexOf('top&quot;')));
  });

  test('exports rotated shapes with four distinct rounded corners', () {
    final artboard = Artboard(
      id: 'artboard',
      name: 'Transformaciones',
      size: const Size2(300, 200),
      background: const ArgbColor(0xffffffff),
      nodes: [
        RectangleNode(
          id: 'shape',
          name: 'Shape',
          position: const Vec2(50, 60),
          size: const Size2(100, 80),
          rotationRadians: math.pi / 4,
          fill: const ArgbColor(0xff123456),
          cornerRadii: const CornerRadii(
            topLeft: 4,
            topRight: 12,
            bottomRight: 20,
            bottomLeft: 28,
          ),
        ),
      ],
    );

    final svg = const SvgDocumentEncoder().encode(artboard);
    expect(svg, contains('<path id="shape"'));
    expect(svg, contains('transform="rotate(45 100 100)"'));
    expect(svg, contains('A 4 4 0 0 1'));
    expect(svg, contains('A 28 28 0 0 1'));
  });
}
