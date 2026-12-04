import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/border_geometry.dart';
import 'package:vectory/src/core/model/text_outline.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';

void main() {
  const codec = DocumentCodec();
  test('outside border extends hit testing and visual bounds', () {
    final node = withBorders(
      const RectangleNode(
        id: 'outlined',
        name: 'Outlined',
        position: Vec2(20, 20),
        size: Size2(40, 40),
        fill: ArgbColor(0xff000000),
      ),
      [
        NodeBorder(
          widths: const BorderWidths.all(8),
          alignment: BorderAlignment.outside,
        ),
      ],
    );
    final artboard = Artboard(
      id: 'artboard',
      name: 'Test',
      size: const Size2(100, 100),
      background: const ArgbColor(0xffffffff),
      nodes: [node],
    );

    expect(node.worldBounds.left, 12);
    expect(node.worldBounds.top, 12);
    expect(artboard.hitTest(const Vec2(14, 40))?.id, 'outlined');
    expect(artboard.hitTest(const Vec2(10, 40)), isNull);
  });
  test('rotated asymmetric outside border expands each visual side', () {
    final node = withBorders(
      const RectangleNode(
        id: 'rotated',
        name: 'Rotated',
        position: Vec2(20, 20),
        size: Size2(40, 20),
        fill: ArgbColor(0xff000000),
        rotationRadians: math.pi / 4,
      ),
      [
        NodeBorder(
          widths: const BorderWidths(top: 2, right: 8, bottom: 6, left: 4),
          alignment: BorderAlignment.outside,
        ),
      ],
    );
    final bounds = node.worldBounds;

    expect(bounds.left, closeTo(40 - 40 / math.sqrt2, .0001));
    expect(bounds.top, closeTo(30 - 36 / math.sqrt2, .0001));
    expect(bounds.right, closeTo(40 + 40 / math.sqrt2, .0001));
    expect(bounds.bottom, closeTo(30 + 44 / math.sqrt2, .0001));
  });
  test('v7 retains ordered fills, text targets, pattern configuration and transforms', () {
    final gradient = FillGradient(
      kind: GradientKind.linear,
      angle: .6,
      stops: const [
        GradientStop(0, ArgbColor(0x80ff0000)),
        GradientStop(1, ArgbColor(0xff00ffff)),
      ],
    );
    final input = [
      NodeBorder(
        gradient: gradient,
        widths: const BorderWidths.all(3),
        textTarget: TextBorderTarget.glyphs,
        style: BorderLineStyle.dashed,
        density: 1.5,
        dashLength: 2.5,
        gapLength: 1.25,
        cap: BorderCap.round,
      ),
      NodeBorder(
        color: const ArgbColor(0xffabcdef),
        alignment: BorderAlignment.outside,
        textTarget: TextBorderTarget.frame,
        widths: const BorderWidths(top: 2, right: 4, bottom: 0, left: 6),
      ),
    ];
    final stack = BorderStack(input);
    input.clear();
    expect(stack.values.length, 2);
    expect(() => stack.values.clear(), throwsUnsupportedError);
    final original = VectoryDocument.sample();
    final text = (original.nodeById('text-1')! as TextNode).copyWith(
      borderStack: stack,
      rotationRadians: .3,
      locked: true,
      visible: false,
    );
    final document = original.replaceNode(text, incrementRevision: false);
    final restored = codec.decode(codec.encode(document));
    expect(restored, document);
    expect(bordersOf(restored.nodeById(text.id)!), stack.values);
    expect(bordersOf(text.movedTo(const Vec2(80, 90))), stack.values);
  });
  test('v6 text frames migrate without changing their appearance', () {
    final source = jsonDecode(
      codec.encode(VectoryDocument.sample()),
    ) as Map<String, dynamic>;
    source['formatVersion'] = 6;
    final nodes = source['artboards'][0]['nodes'] as List<dynamic>;
    for (final node in nodes) {
      node['border'] = {
        'color': 0xff112233,
        'style': 'dotted',
        'alignment': 'outside',
        'widths': {'top': 2, 'right': 4, 'bottom': 6, 'left': 8},
      };
    }
    final restored = codec.decode(jsonEncode(source));
    for (final node in restored.activeArtboard.nodes) {
      expect(bordersOf(node).length, 1);
      expect(borderOf(node)!.textTarget, TextBorderTarget.frame);
      expect(borderOf(node)!.cap, BorderCap.round);
    }
    expect(codec.decode(codec.encode(restored)), restored);
  });
  test(
    'exterior and center accumulate while inside stays on the original figure',
    () {
      final node = withBorders(
        const RectangleNode(
          id: 'r',
          name: 'r',
          position: Vec2(30, 30),
          size: Size2(60, 60),
          fill: ArgbColor(0xffffffff),
        ),
        [
          NodeBorder(widths: const BorderWidths.all(4)),
          NodeBorder(
            widths: const BorderWidths.all(8),
            alignment: BorderAlignment.outside,
          ),
          NodeBorder(
            widths: const BorderWidths.all(6),
            alignment: BorderAlignment.center,
          ),
          NodeBorder(widths: const BorderWidths.all(2)),
          NodeBorder(
            widths: const BorderWidths.all(4),
            alignment: BorderAlignment.outside,
          ),
        ],
      );
      final geometries = nodeBorderGeometries(node);
      expect(
        [for (final layer in geometries) _left(layer.geometry.fill!)],
        [30, 22, 19, 30, 15],
      );
      expect(
        [for (final layer in geometries) _right(layer.geometry.fill!)],
        [90, 98, 101, 90, 105],
      );
      final sides = withBorders(node, [
        NodeBorder(
          alignment: BorderAlignment.outside,
          widths: const BorderWidths(top: 2, right: 4, bottom: 6, left: 8),
        ),
        NodeBorder(
          alignment: BorderAlignment.center,
          widths: const BorderWidths.all(4),
        ),
      ]);
      final outer = nodeBorderGeometries(sides).last.geometry.fill!;
      expect(_left(outer), 20);
      expect(_right(outer), 96);
    },
  );
  test('closed dots and dashes fit integer repetitions and leave a complete seam gap', () {
    const ellipse = ShapeNode(
      id: 'e',
      name: 'e',
      position: Vec2(20, 20),
      size: Size2(80, 80),
      kind: ShapeKind.ellipse,
      fill: ArgbColor(0xffffffff),
    );
    for (final style in [BorderLineStyle.dashed, BorderLineStyle.dotted]) {
      final geometry = borderGeometry(
        ellipse,
        NodeBorder(
          style: style,
          density: 1.35,
          dashLength: 2.25,
          gapLength: 1.75,
          cap: BorderCap.round,
          widths: const BorderWidths.all(5),
          alignment: BorderAlignment.center,
        ),
      );
      final stroke = geometry.strokes.single;
      final length = stroke.path.estimatedLength,
          period = stroke.dash + stroke.gap;
      final repetitions = length / period;
      expect(repetitions, closeTo(repetitions.round(), 1e-9));
      if (style == BorderLineStyle.dotted) {
        expect(stroke.dots.length, repetitions.round());
        final distances = [
          for (var i = 0; i < stroke.dots.length; i++)
            _distance(
              stroke.dots[i],
              stroke.dots[(i + 1) % stroke.dots.length],
            ),
        ];
        expect(
          distances.reduce(math.max) - distances.reduce(math.min),
          lessThan(.01),
        );
      } else {
        expect(stroke.dashes.length, repetitions.round());
        for (final dash in stroke.dashes) {
          expect(dash.closed, isFalse);
          expect(dash.estimatedLength, closeTo(stroke.dash, .005));
        }
        expect(
          (stroke.dashes.first.commands.first as BorderMove).point,
          isNot((stroke.path.commands.first as BorderMove).point),
        );
      }
    }
  });
  test('glyph contours preserve curves, counters, accents and the single line contract', () {
    const node = TextNode(
      id: 't',
      name: 't',
      position: Vec2(20, 20),
      size: Size2(400, 80),
      text: 'Oá ffi AV',
      color: ArgbColor(0xffffffff),
      fontSize: 60,
    );
    final outline = textOutlineFor(node);
    expect(outline.svgData, contains('C '));
    expect(outline.contours.length, greaterThan(8));
    expect(textOutlineFor(node), same(outline));
    expect(
      textOutlineFor(node.copyWith(text: 'O\nABC')).svgData,
      textOutlineFor(node.copyWith(text: 'O')).svgData,
    );
    expect(
      textOutlineFor(node.copyWith(size: const Size2(1, 80), text: 'O'))
          .commands,
      isNotEmpty,
    );
    expect(
      textOutlineFor(
        node.copyWith(size: const Size2(1, 80), text: 'O', fontSize: 2000000),
      ).svgData,
      isNot(contains('Infinity')),
    );
    final glyph = NodeBorder(
      textTarget: TextBorderTarget.glyphs,
      widths: const BorderWidths.all(2),
    );
    final geometry = borderGeometry(node, glyph);
    expect(_right(geometry.fill!), lessThan(node.position.x + node.size.width));
    expect(
      () => withBorders(node, [
        glyph.copyWith(
          widths: const BorderWidths(top: 1, right: 2, bottom: 3, left: 4),
        ),
      ]),
      throwsArgumentError,
    );
  });
  test(
    'invalid pattern, unknown enums and excessive border lists are rejected',
    () {
      for (final density in [0.0, 4.1, double.nan]) {
        expect(() => NodeBorder(density: density), throwsArgumentError);
      }
      expect(
        () => BorderStack(List.generate(33, (_) => NodeBorder())),
        throwsArgumentError,
      );
      final doc = VectoryDocument.sample();
      final document = doc.replaceNode(
        withBorders(doc.nodeById('shape-1')!, [NodeBorder()]),
        incrementRevision: false,
      );
      for (final field in [
        'density',
        'dashLength',
        'gapLength',
        'cap',
        'textTarget',
      ]) {
        final source =
            jsonDecode(codec.encode(document)) as Map<String, dynamic>;
        source['artboards'][0]['nodes'][0]['borders'][0][field] = 'invalid';
        expect(() => codec.decode(jsonEncode(source)), throwsFormatException);
      }
    },
  );
}

double _left(BorderVectorPath path) =>
    path.flattenedContours.expand((p) => p).map((p) => p.x).reduce(math.min);
double _right(BorderVectorPath path) =>
    path.flattenedContours.expand((p) => p).map((p) => p.x).reduce(math.max);
double _distance(Vec2 a, Vec2 b) =>
    math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));
