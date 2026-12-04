import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/export/flutter_png_document_encoder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('encodes the artboard dimensions and paint order', () async {
    final artboard = Artboard(
      id: 'artboard',
      name: 'Pixels',
      size: const Size2(10, 8),
      background: const ArgbColor(0xffffffff),
      nodes: const [
        RectangleNode(
          id: 'red',
          name: 'Red',
          position: Vec2(0, 0),
          size: Size2(10, 8),
          fill: ArgbColor(0xffff0000),
        ),
        RectangleNode(
          id: 'blue',
          name: 'Blue',
          position: Vec2(0, 0),
          size: Size2(5, 8),
          fill: ArgbColor(0xff0000ff),
        ),
      ],
    );

    final bytes = await const FlutterPngDocumentEncoder().encode(
      artboard,
      scale: 2,
    );
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);

    expect(image.width, 20);
    expect(image.height, 16);
    expect(_pixel(rgba!, image.width, 2, 2), const [0, 0, 255, 255]);
    expect(_pixel(rgba, image.width, 18, 2), const [255, 0, 0, 255]);

    image.dispose();
    codec.dispose();
  });

  test('rejects exports beyond the pixel budget', () async {
    final artboard = Artboard(
      id: 'large',
      name: 'Large',
      size: const Size2(9000, 100),
      background: const ArgbColor(0xffffffff),
      nodes: const [],
    );

    await expectLater(
      const FlutterPngDocumentEncoder().encode(artboard),
      throwsStateError,
    );
  });

  test(
    'PNG omits hidden groups and children but retains locked content',
    () async {
      const red = RectangleNode(
        id: 'red',
        name: 'Red',
        position: Vec2(0, 0),
        size: Size2(10, 10),
        fill: ArgbColor(0xffff0000),
      );
      const blue = RectangleNode(
        id: 'blue',
        name: 'Blue',
        position: Vec2(0, 0),
        size: Size2(5, 10),
        fill: ArgbColor(0xff0000ff),
      );
      for (final nodes in <List<DocumentNode>>[
        [red.withLayerState(locked: true), blue.withLayerState(visible: false)],
        [
          red.withLayerState(locked: true),
          GroupNode(
            id: 'hidden-group',
            name: 'Hidden',
            visible: false,
            children: [blue],
          ),
        ],
      ]) {
        final artboard = Artboard(
          id: 'visibility',
          name: 'Visibility',
          size: const Size2(10, 10),
          background: const ArgbColor(0xffffffff),
          nodes: nodes,
        );
        final bytes = await const FlutterPngDocumentEncoder().encode(artboard);
        final codec = await ui.instantiateImageCodec(bytes);
        final image = (await codec.getNextFrame()).image;
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        expect(_pixel(rgba, image.width, 2, 2), const [255, 0, 0, 255]);
        image.dispose();
        codec.dispose();
      }
    },
  );

  test(
    'PNG export paints rotated geometry, not its old axis-aligned box',
    () async {
      final artboard = Artboard(
        id: 'rotated',
        name: 'Rotated',
        size: const Size2(100, 100),
        background: const ArgbColor(0xffffffff),
        nodes: [
          RectangleNode(
            id: 'shape',
            name: 'Shape',
            position: const Vec2(30, 40),
            size: const Size2(40, 20),
            rotationRadians: math.pi / 2,
            fill: const ArgbColor(0xffff0000),
          ),
        ],
      );
      final bytes = await const FlutterPngDocumentEncoder().encode(artboard);
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      final rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;

      expect(_pixel(rgba, image.width, 50, 35), const [255, 0, 0, 255]);
      expect(_pixel(rgba, image.width, 65, 50), const [255, 255, 255, 255]);
      image.dispose();
      codec.dispose();
    },
  );
}

List<int> _pixel(ByteData data, int width, int x, int y) {
  final offset = (y * width + x) * 4;
  return [
    data.getUint8(offset),
    data.getUint8(offset + 1),
    data.getUint8(offset + 2),
    data.getUint8(offset + 3),
  ];
}
