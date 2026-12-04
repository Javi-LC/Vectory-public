import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/rendering/document_image_cache.dart';
import 'package:vectory/src/infrastructure/export/flutter_png_document_encoder.dart';

Future<Uint8List> _tinyPng() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 2, 1),
    ui.Paint()..color = const ui.Color(0xffff0000),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(2, 1);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cache decodes image resources and PNG export paints them', () async {
    final texture = ImageTexture.fromBytes(
      await _tinyPng(),
      mimeType: 'image/png',
    );
    final artboard = Artboard(
      id: 'board',
      name: 'Image',
      size: const Size2(40, 20),
      background: const ArgbColor(0xffffffff),
      nodes: [
        ImageNode(
          id: 'image',
          name: 'Image',
          position: const Vec2(0, 0),
          size: const Size2(40, 20),
          image: texture,
        ),
      ],
    );
    final cache = DocumentImageCache();
    try {
      await cache.prepareArtboard(artboard);
      expect(cache.imageFor(texture), isNotNull);
      expect(cache.sourceSizeFor(texture), const Size2(2, 1));
      final png = await const FlutterPngDocumentEncoder().encode(artboard);
      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      expect((frame.image.width, frame.image.height), (40, 20));
      frame.image.dispose();
      codec.dispose();
    } finally {
      cache.dispose();
    }
  });

  test(
    'texture stack applies node alpha once after layer compositing',
    () async {
      final texture = ImageTexture.fromBytes(
        await _tinyPng(),
        mimeType: 'image/png',
      );
      final artboard = Artboard(
        id: 'board',
        name: 'Layer opacity',
        size: const Size2(40, 20),
        background: const ArgbColor(0xffffffff),
        nodes: [
          RectangleNode(
            id: 'shape',
            name: 'Shape',
            position: const Vec2(0, 0),
            size: const Size2(40, 20),
            fill: const ArgbColor(0x80ffffff),
            textureLayers: [
              ImageTextureLayer(texture: texture, opacity: .5),
              ImageTextureLayer(texture: texture, opacity: .5),
            ],
          ),
        ],
      );
      final png = await const FlutterPngDocumentEncoder().encode(artboard);
      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      try {
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        final green = data!.getUint8((10 * 40 + 20) * 4 + 1);
        // Two 50% red layers make 75% red, then the 50% node opacity makes
        // 37.5% red over white (green ~= 159).
        expect(green, inInclusiveRange(156, 162));
      } finally {
        frame.image.dispose();
        codec.dispose();
      }
    },
  );

  test('a textured dashed border retains its base color and opacity', () async {
    final texture = ImageTexture.fromBytes(
      await _tinyPng(),
      mimeType: 'image/png',
    );
    final artboard = Artboard(
      id: 'board',
      name: 'Textured border',
      size: const Size2(40, 20),
      background: const ArgbColor(0xffffffff),
      nodes: [
        RectangleNode(
          id: 'shape',
          name: 'Shape',
          position: const Vec2(6, 6),
          size: const Size2(28, 8),
          fill: const ArgbColor(0x80000000),
          border: NodeBorder(
            color: const ArgbColor(0xff0000ff),
            style: BorderLineStyle.dashed,
            alignment: BorderAlignment.outside,
            widths: const BorderWidths.all(3),
            includeBaseColor: true,
            textureLayers: [ImageTextureLayer(texture: texture, opacity: 0)],
          ),
        ),
      ],
    );
    final png = await const FlutterPngDocumentEncoder().encode(artboard);
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    try {
      final data = (await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final bluePixels = [
        for (var offset = 0; offset < data.lengthInBytes; offset += 4)
          if (data.getUint8(offset + 2) > data.getUint8(offset) + 40)
            data.getUint8(offset),
      ];
      expect(bluePixels, isNotEmpty);
      expect(
        bluePixels.reduce((a, b) => a < b ? a : b),
        inInclusiveRange(125, 135),
      );
    } finally {
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('decoder reports malformed embedded data', () async {
    final texture = ImageTexture.fromBytes(
      Uint8List.fromList([1, 2, 3]),
      mimeType: 'image/png',
    );
    final artboard = Artboard(
      id: 'board',
      name: 'Broken image',
      size: const Size2(40, 20),
      background: const ArgbColor(0xffffffff),
      nodes: [
        ImageNode(
          id: 'image',
          name: 'Image',
          position: const Vec2(0, 0),
          size: const Size2(40, 20),
          image: texture,
        ),
      ],
    );
    final cache = DocumentImageCache();
    try {
      await expectLater(cache.prepareArtboard(artboard), throwsFormatException);
    } finally {
      cache.dispose();
    }
  });
}
