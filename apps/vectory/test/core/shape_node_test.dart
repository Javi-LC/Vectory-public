import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  for (final kind in [ShapeKind.ellipse, ShapeKind.triangle, ShapeKind.star]) {
    test('${kind.name} survives commands, flags, native storage and SVG', () {
      final controller = EditorController();
      addTearDown(controller.dispose);
      final before = controller.document;
      controller.addShape(kind);
      final shape = controller.selectedNode! as ShapeNode;
      controller.updateSelectedSize(width: 230, height: 180);
      controller.updateSelectedRotationDegrees(30);
      controller.updateSelectedColor(const ArgbColor(0x884488aa));
      final edited = controller.selectedNode! as ShapeNode;
      expect(edited.kind, kind);
      expect(edited.rotationRadians, closeTo(math.pi / 6, 1e-8));
      const codec = DocumentCodec();
      expect(
        codec.decode(codec.encode(controller.document)),
        controller.document,
      );
      final svg = const SvgDocumentEncoder().encode(
        controller.document.activeArtboard,
      );
      expect(
        svg,
        contains(kind == ShapeKind.ellipse ? '<ellipse' : '<polygon'),
      );
      expect(svg, contains('fill="#4488AA"'));
      controller.setNodeVisible(shape.id, false);
      expect(
        const SvgDocumentEncoder().encode(controller.document.activeArtboard),
        isNot(contains('id="${shape.id}"')),
      );
      controller.undo();
      expect(controller.selectedNode, edited);
      controller.undo();
      controller.undo();
      controller.undo();
      controller.undo();
      expect(controller.document.activeArtboard, before.activeArtboard);
    });
  }

  test(
    'ellipse and triangle hit tests do not select empty bounding corners',
    () {
      const ellipse = ShapeNode(
        id: 'e',
        name: 'Elipse',
        position: Vec2(10, 20),
        size: Size2(100, 80),
        kind: ShapeKind.ellipse,
        fill: ArgbColor(0xffffffff),
      );
      expect(ellipse.contains(const Vec2(60, 60)), isTrue);
      expect(ellipse.contains(const Vec2(11, 21)), isFalse);
      final triangle = ShapeNode(
        id: 't',
        name: 'Triángulo',
        position: const Vec2(0, 0),
        size: const Size2(100, 100),
        kind: ShapeKind.triangle,
        fill: const ArgbColor(0xffffffff),
        rotationRadians: math.pi / 2,
      );
      expect(
        triangle.contains(triangle.localToWorld(const Vec2(0, 0))),
        isTrue,
      );
      expect(
        triangle.contains(triangle.localToWorld(const Vec2(-49, -49))),
        isFalse,
      );
    },
  );

  test('version 3 remains readable; unknown shape kinds are rejected', () {
    const codec = DocumentCodec();
    final source = jsonDecode(
      codec.encode(VectoryDocument.sample()),
    ) as Map<String, dynamic>;
    source['formatVersion'] = 3;
    expect(codec.decode(jsonEncode(source)), VectoryDocument.sample());
    final controller = EditorController()..addShape(ShapeKind.star);
    addTearDown(controller.dispose);
    final shaped =
        jsonDecode(codec.encode(controller.document)) as Map<String, dynamic>;
    (shaped['artboards'][0]['nodes'].last as Map<String, dynamic>)['shape'] =
        'unsupported';
    expect(() => codec.decode(jsonEncode(shaped)), throwsFormatException);
  });
}
