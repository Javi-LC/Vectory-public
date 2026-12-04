import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/export/svg_document_encoder.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/export/flutter_png_document_encoder.dart';
import 'package:vectory/src/rendering/node_border.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final alignment in BorderAlignment.values) {
    for (final style in BorderLineStyle.values) {
      test('PNG and SVG preserve $style $alignment border placement', () async {
        final board = _board(
          RectangleNode(
            id: 'r',
            name: 'r',
            position: const Vec2(30, 30),
            size: const Size2(60, 60),
            fill: const ArgbColor(0xff0000ff),
            cornerRadii: const CornerRadii.all(8),
            border: NodeBorder(
              color: const ArgbColor(0xffff0000),
              widths: const BorderWidths.all(8),
              style: style,
              alignment: alignment,
            ),
          ),
        );
        // Check geometry at 4x; low-resolution analytic/cubic circle AA differs
        // between the host PNG rasterizer and the independent SVG decoder.
        const dimension = 480;
        final png = await _png(board, scale: 4);
        final svg = await _svg(board, scale: 4);
        final red = <(int, int)>[], svgRed = <(int, int)>[];
        for (var y = 0; y < dimension; y++) {
          for (var x = 0; x < dimension; x++) {
            if (_red(png, x, y, dimension)) red.add((x, y));
            if (_red(svg, x, y, dimension)) svgRed.add((x, y));
          }
        }
        expect(red, isNotEmpty);
        expect(svgRed, isNotEmpty);
        final left = switch (alignment) {
          BorderAlignment.inside => 120,
          BorderAlignment.center => 104,
          BorderAlignment.outside => 88,
        };
        expect(red.map((p) => p.$1).reduce((a, b) => a < b ? a : b), left);
        expect(svgRed.map((p) => p.$1).reduce((a, b) => a < b ? a : b), left);
        expect(svgRed.length, closeTo(red.length, red.length * .04 + 12));
        expect(_red(png, 240, 240, dimension), isFalse);
        expect(_red(svg, 240, 240, dimension), isFalse);
      });
    }
  }
  test('a thick inside border keeps rounded corners in PNG and SVG', () async {
    final board = _board(
      RectangleNode(
        id: 'r',
        name: 'r',
        position: const Vec2(20, 20),
        size: const Size2(80, 80),
        fill: const ArgbColor(0xff0000ff),
        cornerRadii: const CornerRadii.all(16),
        border: NodeBorder(
          color: const ArgbColor(0xffff0000),
          widths: const BorderWidths.all(24),
          alignment: BorderAlignment.inside,
        ),
      ),
    );
    for (final pixels in [
      await _png(board, scale: 4),
      await _svg(board, scale: 4),
    ]) {
      expect(_red(pixels, 181, 181, 480), isTrue);
      expect(_red(pixels, 240, 240, 480), isFalse);
    }
  });
  for (final style in BorderLineStyle.values) {
    test(
      'separate sides including zero survive both vector and raster export ($style)',
      () async {
        final board = _board(
          RectangleNode(
            id: 'r',
            name: 'r',
            position: const Vec2(30, 30),
            size: const Size2(60, 60),
            fill: const ArgbColor(0xff0000ff),
            border: NodeBorder(
              color: const ArgbColor(0xffff0000),
              style: style,
              widths: const BorderWidths(top: 4, right: 8, bottom: 12, left: 0),
              alignment: BorderAlignment.outside,
            ),
          ),
        );
        for (final pixels in [await _png(board), await _svg(board)]) {
          expect(
            [for (var y = 40; y < 80; y++) _red(pixels, 29, y)].any((p) => p),
            isFalse,
          );
          expect(
            [for (var x = 40; x < 80; x++) _red(pixels, x, 28)].any((p) => p),
            isTrue,
          );
          expect(
            [for (var y = 40; y < 80; y++) _red(pixels, 96, y)].any((p) => p),
            isTrue,
          );
          expect(
            [for (var x = 40; x < 80; x++) _red(pixels, x, 99)].any((p) => p),
            isTrue,
          );
          expect(_red(pixels, 60, 60), isFalse);
        }
      },
    );
  }
  test('primitive exterior clip, rotation, inherited visibility and artboard clipping', () async {
    for (final kind in [
      ShapeKind.ellipse,
      ShapeKind.triangle,
      ShapeKind.star,
    ]) {
      final board = _board(
        ShapeNode(
          id: 's',
          name: 's',
          position: const Vec2(30, 30),
          size: const Size2(60, 60),
          kind: kind,
          fill: const ArgbColor(0xff0000ff),
          rotationRadians: .3,
          border: NodeBorder(
            color: const ArgbColor(0xffff0000),
            widths: const BorderWidths.all(8),
            alignment: BorderAlignment.outside,
          ),
        ),
      );
      for (final pixels in [await _png(board), await _svg(board)]) {
        expect(
          [
            for (var i = 0; i < pixels.length; i += 4)
              pixels[i] > 180 && pixels[i + 2] < 60 && pixels[i + 3] > 180,
          ].any((v) => v),
          isTrue,
        );
        expect(_red(pixels, 60, 60), isFalse);
      }
      final hidden = _board(
        GroupNode(id: 'g', name: 'g', children: board.nodes, visible: false),
      );
      expect((await _png(hidden)).every((v) => v == 0), isTrue);
      expect((await _svg(hidden)).every((v) => v == 0), isTrue);
    }
  });
  test(
    'border alpha follows opacity and expands the visual bounds only',
    () async {
      final node = RectangleNode(
        id: 'r',
        name: 'r',
        position: const Vec2(30, 30),
        size: const Size2(60, 60),
        fill: const ArgbColor(0x800000ff),
        border: NodeBorder(
          color: const ArgbColor(0x80ff0000),
          widths: const BorderWidths.all(8),
          alignment: BorderAlignment.outside,
        ),
      );
      expect(node.worldBounds.left, 22);
      expect(node.position, const Vec2(30, 30));
      expect(node.size, const Size2(60, 60));
      for (final pixels in [
        await _png(_board(node)),
        await _svg(_board(node)),
      ]) {
        expect(pixels[(50 * 120 + 25) * 4 + 3], closeTo(64, 2));
      }
    },
  );
  test('retained paths equal cold painting and invalidate when an immutable node changes', () async {
    clearNodeBorderPaintCache();
    for (final style in BorderLineStyle.values) {
      for (final alignment in BorderAlignment.values) {
        final node = RectangleNode(
          id: 'r',
          name: 'r',
          position: const Vec2(30, 30),
          size: const Size2(60, 60),
          fill: const ArgbColor(0x80ffffff),
          cornerRadii: const CornerRadii(
            topLeft: 3,
            topRight: 10,
            bottomRight: 15,
            bottomLeft: 20,
          ),
          border: NodeBorder(
            color: const ArgbColor(0x80ff0000),
            style: style,
            alignment: alignment,
            widths: const BorderWidths(top: 3, right: 6, bottom: 0, left: 10),
          ),
        );
        for (final version in [
          node,
          node.copyWith(size: const Size2(45, 40)),
          node.copyWith(fill: const ArgbColor(0xffffffff)),
          node.copyWith(
            border: node.border!.copyWith(color: const ArgbColor(0xff00ff00)),
          ),
          node.movedTo(const Vec2(12, 18)),
        ]) {
          final reference = await _borderPixels(version, cached: false);
          expect(await _borderPixels(version, cached: true), reference);
          expect(await _borderPixels(version, cached: true), reference);
        }
      }
    }
    for (var i = 0; i < 324; i++) {
      final node = RectangleNode(
        id: 'r$i',
        name: '',
        position: const Vec2(0, 0),
        size: const Size2(100, 60),
        fill: const ArgbColor(0xffffffff),
        border: NodeBorder(
          style: BorderLineStyle.dashed,
          widths: BorderWidths.all(i < 300 ? 4 : .000001),
        ),
      );
      final recorder = ui.PictureRecorder();
      paintNodeBorder(ui.Canvas(recorder), node);
      recorder.endRecording().dispose();
    }
    expect(nodeBorderPaintCacheSize.entries, lessThanOrEqualTo(256));
    expect(nodeBorderPaintCacheSize.parts, lessThanOrEqualTo(131072));
    clearNodeBorderPaintCache();
  });
}

Artboard _board(DocumentNode node) => Artboard(
  id: 'a',
  name: 'a',
  size: const Size2(120, 120),
  background: const ArgbColor(0),
  nodes: [node],
);
bool _red(Uint8List p, int x, int y, [int dimension = 120]) =>
    p[(y * dimension + x) * 4] > 180 &&
    p[(y * dimension + x) * 4 + 2] < 60 &&
    p[(y * dimension + x) * 4 + 3] > 180;
Future<Uint8List> _png(Artboard board, {double scale = 1}) async {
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

Future<Uint8List> _svg(Artboard board, {double scale = 1}) async {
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
  picture.dispose();
  final data = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  image.dispose();
  info.picture.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _borderPixels(
  DocumentNode node, {
  required bool cached,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (cached) {
    paintNodeBorder(canvas, node);
  } else {
    paintNodeBorderUncached(canvas, node);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(120, 120);
  final bytes = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  image.dispose();
  picture.dispose();
  return bytes!.buffer.asUint8List();
}
