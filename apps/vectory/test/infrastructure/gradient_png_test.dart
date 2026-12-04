import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/export/flutter_png_document_encoder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final kind in GradientKind.values) {
    test('PNG renders $kind spatially with stop and object alpha', () async {
      final fill = FillGradient(
        kind: kind,
        stops: const [
          GradientStop(0, ArgbColor(0x80ff0000)),
          GradientStop(1, ArgbColor(0x800000ff)),
        ],
      );
      final board = Artboard(
        id: 'a',
        name: 'a',
        size: const Size2(100, 100),
        background: const ArgbColor(0),
        nodes: [
          RectangleNode(
            id: 'r',
            name: 'r',
            position: const Vec2(10, 10),
            size: const Size2(80, 80),
            fill: const ArgbColor(0x80ffffff),
            gradient: fill,
          ),
        ],
      );
      final bytes = await const FlutterPngDocumentEncoder().encode(board);
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      final rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      List<int> pixel(int x, int y) => [
        for (var c = 0; c < 4; c++) rgba.getUint8((y * 100 + x) * 4 + c),
      ];
      expect(pixel(5, 5)[3], 0);
      final a = switch (kind) {
        GradientKind.linear => pixel(15, 50),
        GradientKind.radial => pixel(51, 51),
        GradientKind.angular => pixel(80, 52),
      };
      final b = switch (kind) {
        GradientKind.linear => pixel(85, 50),
        GradientKind.radial => pixel(85, 50),
        GradientKind.angular => pixel(80, 48),
      };
      expect(a[0], greaterThan(a[2]));
      expect(b[2], greaterThan(b[0]));
      expect(a[3], closeTo(64, 2));
      expect(b[3], closeTo(64, 2));
      image.dispose();
      codec.dispose();
    });
  }
  test(
    'text gradient moves with glyphs rather than remaining in page coordinates',
    () async {
      final fill = FillGradient(
        kind: GradientKind.linear,
        stops: const [
          GradientStop(0, ArgbColor(0xffff0000)),
          GradientStop(1, ArgbColor(0xff0000ff)),
        ],
      );
      final samples = <List<int>>[];
      for (final offset in [0.0, 40.0]) {
        final board = Artboard(
          id: 'a',
          name: 'a',
          size: const Size2(100, 40),
          background: const ArgbColor(0),
          nodes: [
            TextNode(
              id: 't',
              name: 't',
              position: Vec2(offset, 0),
              size: const Size2(40, 30),
              text: 'HH',
              fontSize: 20,
              color: const ArgbColor(0xffffffff),
              gradient: fill,
            ),
          ],
        );
        final bytes = await const FlutterPngDocumentEncoder().encode(board);
        final codec = await ui.instantiateImageCodec(bytes);
        final image = (await codec.getNextFrame()).image;
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        ))!;
        samples.add([
          for (var y = 0; y < 25; y++)
            for (var x = 0; x < 40; x++)
              for (var c = 0; c < 4; c++)
                rgba.getUint8((y * 100 + x + offset.toInt()) * 4 + c),
        ]);
        image.dispose();
        codec.dispose();
      }
      expect(samples[0].any((value) => value > 0), isTrue);
      expect(samples[1], samples[0]);
    },
  );
}
