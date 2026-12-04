import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/export/flutter_png_document_encoder.dart';
import 'package:vectory/src/rendering/node_border.dart';

void main() {
  final gradient = FillGradient(
    kind: GradientKind.linear,
    stops: const [
      GradientStop(0, ArgbColor(0xffff0000)),
      GradientStop(1, ArgbColor(0xff00ff00)),
    ],
  );
  for (final style in BorderLineStyle.values) {
    for (final alignment in BorderAlignment.values) {
      test(
        'glyph ${style.name} ${alignment.name} retains counters and gradient in PNG/SVG',
        () async {
          final node = TextNode(
            id: 't',
            name: 'O',
            position: const Vec2(20, 30),
            size: const Size2(80, 60),
            text: 'O',
            color: const ArgbColor(0xff0000ff),
            fontSize: 60,
            borderStack: BorderStack([
              NodeBorder(
                textTarget: TextBorderTarget.glyphs,
                gradient: gradient,
                style: style,
                alignment: alignment,
                widths: const BorderWidths.all(3),
                density: 1.3,
                cap: BorderCap.round,
              ),
            ]),
          );
          final board = _board(node);
          final png = await _png(board, 4), svg = await _svg(board, 4);
          expect(_difference(png, svg), lessThan(1.5));
          expect(_pixel(png, 44 * 4, 56 * 4, 480)[3], 0);
          expect(_pixel(svg, 44 * 4, 56 * 4, 480)[3], 0);
          expect(_pixel(png, 98 * 4, 56 * 4, 480)[3], 0);
          final encoded = const SvgDocumentEncoder().encode(board);
          expect(encoded, isNot(contains('<text')));
          expect(encoded, contains('<linearGradient'));
          expect(encoded, isNot(contains('<image')));
          expect(
            [
              for (var i = 0; i < png.length; i += 4)
                png[i] > 100 && png[i + 2] < 40 && png[i + 3] > 180,
            ].any((v) => v),
            isTrue,
          );
        },
      );
    }
  }
  test('multiple borders anchor inside to the figure and center to the latest exterior', () async {
    final node = RectangleNode(
      id: 'r',
      name: 'r',
      position: const Vec2(30, 30),
      size: const Size2(60, 60),
      fill: const ArgbColor(0xff0000ff),
      borderStack: BorderStack([
        NodeBorder(
          color: const ArgbColor(0xffff0000),
          widths: const BorderWidths.all(4),
        ),
        NodeBorder(
          color: const ArgbColor(0xff00ff00),
          widths: const BorderWidths.all(5),
          alignment: BorderAlignment.outside,
        ),
        NodeBorder(
          color: const ArgbColor(0xffffff00),
          widths: const BorderWidths.all(4),
          alignment: BorderAlignment.center,
        ),
        NodeBorder(
          color: const ArgbColor(0xffff00ff),
          widths: const BorderWidths.all(2),
        ),
        NodeBorder(
          color: const ArgbColor(0xff00ffff),
          widths: const BorderWidths.all(2),
          alignment: BorderAlignment.outside,
        ),
      ]),
    );
    for (final pixels in [
      await _png(_board(node), 1),
      await _svg(_board(node), 1),
    ]) {
      expect(_pixel(pixels, 22, 60, 120), [0, 255, 255, 255]);
      expect(_pixel(pixels, 24, 60, 120), [255, 255, 0, 255]);
      expect(_pixel(pixels, 28, 60, 120), [0, 255, 0, 255]);
      expect(_pixel(pixels, 31, 60, 120), [255, 0, 255, 255]);
      expect(_pixel(pixels, 33, 60, 120), [255, 0, 0, 255]);
      expect(_pixel(pixels, 60, 60, 120), [0, 0, 255, 255]);
    }
  });
  for (final kind in [ShapeKind.ellipse, ShapeKind.triangle, ShapeKind.star]) {
    test(
      'stacked ${kind.name} contours remain vector and agree with PNG',
      () async {
        final node = ShapeNode(
          id: 'vectory-border-4',
          name: 's',
          position: const Vec2(30, 30),
          size: const Size2(60, 60),
          kind: kind,
          fill: const ArgbColor(0xff0000ff),
          borderStack: BorderStack([
            NodeBorder(
              widths: const BorderWidths.all(4),
              alignment: BorderAlignment.outside,
            ),
            NodeBorder(
              gradient: gradient,
              widths: const BorderWidths.all(5),
              alignment: BorderAlignment.center,
            ),
          ]),
        );
        final board = _board(node);
        expect(
          _difference(await _png(board, 4), await _svg(board, 4)),
          lessThan(1.5),
        );
        final encoded = const SvgDocumentEncoder().encode(board);
        final ids = RegExp('id="([^"]+)"')
            .allMatches(encoded)
            .map((m) => m.group(1))
            .toList();
        expect(ids.toSet().length, ids.length);
        expect(encoded, isNot(contains('<image')));
      },
    );
  }
  test('glyph and frame targets differ, square dots work and cached paints match reference', () async {
    final node = TextNode(
      id: 't',
      name: 't',
      position: const Vec2(20, 30),
      size: const Size2(80, 60),
      text: 'O',
      color: const ArgbColor(0xff0000ff),
      fontSize: 60,
      borderStack: BorderStack([
        NodeBorder(
          textTarget: TextBorderTarget.glyphs,
          gradient: gradient,
          widths: const BorderWidths.all(4),
          alignment: BorderAlignment.outside,
          style: BorderLineStyle.dotted,
          cap: BorderCap.flat,
        ),
      ]),
    );
    final frame = withBorders(node, [
      bordersOf(node).single.copyWith(textTarget: TextBorderTarget.frame),
    ]);
    expect(
      await _png(_board(node), 1),
      isNot(equals(await _png(_board(frame), 1))),
    );
    expect(
      _difference(await _png(_board(node), 4), await _svg(_board(node), 4)),
      lessThan(1.5),
    );
    clearNodeBorderPaintCache();
    expect(await _border(node, true), await _border(node, false));
    final changed = node.copyWith(
      borderStack: BorderStack([
        bordersOf(node).single.copyWith(cap: BorderCap.round),
        NodeBorder(
          textTarget: TextBorderTarget.frame,
          alignment: BorderAlignment.outside,
        ),
      ]),
    );
    expect(await _border(changed, true), await _border(changed, false));
    expect(
      await _border(changed, true),
      isNot(equals(await _border(node, true))),
    );
  });
  test('angular border stays editable/PNG and retains the explicit SVG restriction', () async {
    final node = withBorders(
      VectoryDocument.sample().nodeById('shape-1')!.movedTo(const Vec2(20, 20)),
      [
        NodeBorder(
          gradient: gradient.copyWith(kind: GradientKind.angular),
          widths: const BorderWidths.all(4),
        ),
      ],
    );
    expect(await _png(_board(node), 1), isNotEmpty);
    expect(
      () => const SvgDocumentEncoder().encode(_board(node)),
      throwsFormatException,
    );
  });
}

Artboard _board(DocumentNode node) => Artboard(
  id: 'a',
  name: 'a',
  size: const Size2(120, 120),
  background: const ArgbColor(0),
  nodes: [node],
);
List<int> _pixel(Uint8List pixels, int x, int y, int dimension) =>
    pixels.sublist((y * dimension + x) * 4, (y * dimension + x) * 4 + 4);
double _difference(Uint8List a, Uint8List b) {
  expect(a.length, b.length);
  var sum = 0;
  for (var i = 0; i < a.length; i++) {
    sum += (a[i] - b[i]).abs();
  }
  return sum / a.length;
}

Future<Uint8List> _png(Artboard board, double scale) async {
  final bytes = await const FlutterPngDocumentEncoder().encode(
    board,
    scale: scale,
  );
  final codec = await ui.instantiateImageCodec(bytes);
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  image.dispose();
  codec.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _svg(Artboard board, double scale) async {
  final info = await vg.loadPicture(
    SvgStringLoader(const SvgDocumentEncoder().encode(board)),
    null,
  );
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..scale(scale);
  canvas.drawPicture(info.picture);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (120 * scale).round(),
    (120 * scale).round(),
  );
  final data = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  image.dispose();
  picture.dispose();
  info.picture.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _border(DocumentNode node, bool retained) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (retained) {
    paintNodeBorder(canvas, node);
  } else {
    paintNodeBorderUncached(canvas, node);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(120, 120);
  final data = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}
