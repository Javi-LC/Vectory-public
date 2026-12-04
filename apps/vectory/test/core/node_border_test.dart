import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/border_geometry.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  const codec = DocumentCodec();
  for (final style in BorderLineStyle.values) {
    for (final alignment in BorderAlignment.values) {
      test('$style $alignment survives v7 with fill, text and geometry', () {
        var document = VectoryDocument.sample();
        final fill = FillGradient(
          kind: GradientKind.radial,
          stops: const [
            GradientStop(0, ArgbColor(0xffff0000)),
            GradientStop(1, ArgbColor(0xff0000ff)),
          ],
        );
        for (final id in ['shape-1', 'text-1']) {
          final border = NodeBorder(
            color: const ArgbColor(0x80445566),
            style: style,
            alignment: alignment,
            widths: const BorderWidths(top: 2, right: 0, bottom: 8, left: 4),
          );
          final node = withBorder(
            withGradient(document.nodeById(id)!, fill),
            border,
          );
          document = document.replaceNode(node, incrementRevision: false);
          expect(
            borderOf(
              node.movedTo(const Vec2(30, 40)).withLayerState(locked: true),
            ),
            border,
          );
        }
        final ellipse = ShapeNode(
          id: 'ellipse',
          name: 'Ellipse',
          position: const Vec2(30, 40),
          size: const Size2(100, 50),
          kind: ShapeKind.ellipse,
          fill: const ArgbColor(0xffffffff),
          border: NodeBorder(
            style: style,
            alignment: alignment,
            widths: const BorderWidths.all(7),
          ),
        );
        document = document.insertNode(
          node: ellipse,
          artboardId: document.activeArtboard.id,
          parentNodeId: null,
          index: document.activeArtboard.nodes.length,
        );
        expect(codec.decode(codec.encode(document)), document);
        expect(
          codec.encode(document),
          contains('"formatVersion": ${VectoryDocument.currentFormatVersion}'),
        );
      });
    }
  }
  test('v5 gradient documents open with absent borders', () {
    final node = withGradient(
      VectoryDocument.sample().nodeById('shape-1')!,
      FillGradient(
        kind: GradientKind.linear,
        stops: const [
          GradientStop(0, ArgbColor(0xffff0000)),
          GradientStop(1, ArgbColor(0xff0000ff)),
        ],
      ),
    );
    final document = VectoryDocument.sample().replaceNode(
      node,
      incrementRevision: false,
    );
    final data = jsonDecode(codec.encode(document)) as Map<String, dynamic>;
    data['formatVersion'] = 5;
    expect(codec.decode(jsonEncode(data)), document);
    expect(borderOf(codec.decode(jsonEncode(data)).nodeById(node.id)!), isNull);
  });
  test('invalid widths and unknown border contracts fail explicitly', () {
    for (final width in [-1.0, double.nan, double.infinity, 1025.0]) {
      expect(
        () => NodeBorder(widths: BorderWidths.all(width)),
        throwsArgumentError,
      );
    }
    final document = VectoryDocument.sample().replaceNode(
      withBorder(VectoryDocument.sample().nodeById('shape-1')!, NodeBorder()),
      incrementRevision: false,
    );
    for (final field in ['style', 'alignment', 'color', 'widths']) {
      final data = jsonDecode(codec.encode(document)) as Map<String, dynamic>;
      data['artboards'][0]['nodes'][0]['borders'][0][field] = field == 'widths'
          ? {'top': -1, 'right': 1, 'bottom': 1, 'left': 1}
          : 'unknown';
      expect(() => codec.decode(jsonEncode(data)), throwsFormatException);
    }
    final shape = const ShapeNode(
      id: 's',
      name: 's',
      position: Vec2(0, 0),
      size: Size2(30, 30),
      kind: ShapeKind.star,
      fill: ArgbColor(0xffffffff),
    );
    expect(
      () => withBorder(
        shape,
        NodeBorder(
          widths: const BorderWidths(top: 2, right: 3, bottom: 4, left: 5),
        ),
      ),
      throwsArgumentError,
    );
    final data = jsonDecode(codec.encode(document)) as Map<String, dynamic>;
    final node = data['artboards'][0]['nodes'][0];
    node['type'] = 'shape';
    node['shape'] = 'ellipse';
    node['borders'][0]['widths']['top'] = 2;
    expect(() => codec.decode(jsonEncode(data)), throwsFormatException);
  });
  test(
    'large widths, zero sides and subpixel patterns remain bounded vectors',
    () {
      final node = VectoryDocument.sample().nodeById('shape-1')!;
      expect(
        borderGeometry(
          node,
          NodeBorder(widths: const BorderWidths.all(0)),
        ).fill,
        isNull,
      );
      final full = borderGeometry(
        node,
        NodeBorder(widths: const BorderWidths.all(1024)),
      );
      expect(full.fill, isNotNull);
      for (final style in [BorderLineStyle.dashed, BorderLineStyle.dotted]) {
        final geometry = borderGeometry(
          node,
          NodeBorder(style: style, widths: const BorderWidths.all(.000001)),
        );
        for (final stroke in geometry.strokes) {
          expect(
            stroke.path.estimatedLength / (stroke.dash + stroke.gap),
            lessThanOrEqualTo(4096),
          );
          expect(stroke.path.svgData, isNot(contains('NaN')));
        }
      }
    },
  );
}
