import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/glass_material.dart';
import 'package:vectory/src/core/model/text_outline.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/export/flutter_png_document_encoder.dart';
import 'package:vectory/src/rendering/document_canvas_renderer.dart';
import 'package:vectory/src/rendering/document_glass_renderer.dart';
import 'package:vectory/src/rendering/glass_material.dart';
import 'package:vectory/src/rendering/node_border.dart';

final _neutral = GlassMaterial(
  blur: 0,
  refraction: 0,
  reflection: 0,
  tint: const ArgbColor(0),
);

Artboard _board(List<DocumentNode> nodes, {int background = 0}) => Artboard(
  id: 'board',
  name: 'Glass test',
  size: const Size2(160, 120),
  background: ArgbColor(background),
  nodes: nodes,
);

RectangleNode _glass(String id, {GlassMaterial? material}) => RectangleNode(
  id: id,
  name: id,
  position: const Vec2(20, 20),
  size: const Size2(100, 80),
  fill: const ArgbColor(0xffffffff),
  glass: material ?? _neutral,
);

const _red = RectangleNode(
  id: 'red',
  name: 'Red substrate',
  position: Vec2(0, 0),
  size: Size2(160, 120),
  fill: ArgbColor(0x80ff0000),
);
const _front = RectangleNode(
  id: 'front',
  name: 'Foreground',
  position: Vec2(60, 50),
  size: Size2(10, 10),
  fill: ArgbColor(0xff00ff00),
);

Future<Uint8List> _raster(
  Artboard board,
  DocumentGlassRenderer renderer,
) async {
  final recorder = ui.PictureRecorder();
  ui.Picture? picture;
  try {
    paintArtboardContent(ui.Canvas(recorder), board, glassRenderer: renderer);
    picture = recorder.endRecording();
    final image = await picture.toImage(160, 120);
    try {
      return (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    if (recorder.isRecording) recorder.endRecording().dispose();
    picture?.dispose();
  }
}

void _record(
  Artboard board,
  DocumentGlassRenderer renderer, {
  double demand = 1,
}) {
  final recorder = ui.PictureRecorder();
  try {
    paintArtboardContent(
      ui.Canvas(recorder),
      board,
      glassRenderer: renderer,
      demand: demand,
    );
  } finally {
    recorder.endRecording().dispose();
  }
}

List<int> _pixel(Uint8List rgba, int x, int y, {int width = 160}) =>
    rgba.sublist((y * width + x) * 4, (y * width + x) * 4 + 4);

Future<({Uint8List rgba, int width, int height})> _png(
  Artboard board, {
  double scale = 1,
}) async {
  final bytes = await const FlutterPngDocumentEncoder().encode(
    board,
    scale: scale,
  );
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      return (
        rgba: (await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        ))!.buffer.asUint8List(),
        width: image.width,
        height: image.height,
      );
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureDocumentGlassProgram);

  test(
    'neutral glass in nested groups preserves prefix alpha and foreground',
    () async {
      final renderer = DocumentGlassRenderer(exporting: true);
      addTearDown(renderer.dispose);
      final actual = await _raster(
        _board([
          _red,
          GroupNode(
            id: 'outer',
            name: 'Outer',
            children: [
              _glass('first'),
              GroupNode(
                id: 'inner',
                name: 'Inner',
                children: [_glass('second')],
              ),
            ],
          ),
          GroupNode(
            id: 'hidden',
            name: 'Hidden',
            visible: false,
            children: [_glass('hidden-glass', material: GlassMaterial.regular)],
          ),
          _front,
        ]),
        renderer,
      );
      final reference = await _raster(
        _board([_red, _front]),
        DocumentGlassRenderer(),
      );
      for (final (x, y) in [(5, 5), (45, 40), (95, 80), (65, 55)]) {
        expect(_pixel(actual, x, y), _pixel(reference, x, y));
      }
      expect(renderer.surfaceGenerations, 2);
    },
  );

  test(
    'later glass samples earlier material across groups exactly once',
    () async {
      final renderer = DocumentGlassRenderer(exporting: true);
      addTearDown(renderer.dispose);
      final pixels = await _raster(
        _board([
          GroupNode(
            id: 'group',
            name: 'Group',
            children: [
              _glass(
                'red-tint',
                material: _neutral.copyWith(tint: const ArgbColor(0x80ff0000)),
              ),
            ],
          ),
          _glass(
            'blue-tint',
            material: _neutral.copyWith(tint: const ArgbColor(0x800000ff)),
          ),
          _front,
        ]),
        renderer,
      );
      final mixed = _pixel(pixels, 45, 40);
      expect(mixed[0], closeTo(85, 1));
      expect(mixed[1], 0);
      expect(mixed[2], closeTo(170, 1));
      expect(mixed[3], closeTo(192, 1));
      expect(_pixel(pixels, 65, 55), [0, 255, 0, 255]);
      expect(_pixel(pixels, 5, 5), [0, 0, 0, 0]);
    },
  );

  test(
    'prefix reuse follows material edits, foreground, movement and geometry',
    () {
      final renderer = DocumentGlassRenderer(exporting: true);
      addTearDown(renderer.dispose);
      final first = _glass('first');
      final second = _glass('second');
      final board = _board([_red, first, second, _front]);
      _record(board, renderer);
      expect(renderer.sceneGenerations, 1);
      expect(renderer.backdropGenerations, 2);
      expect(renderer.surfaceGenerations, 2);
      for (var frame = 0; frame < 60; frame++) {
        _record(board, renderer);
      }
      expect(renderer.sceneGenerations, 1);
      _record(board.replaceNode(_front.movedTo(const Vec2(75, 50))), renderer);
      expect(renderer.backdropGenerations, 2);
      final tinted = first.copyWith(
        glass: _neutral.copyWith(tint: const ArgbColor(0x40ffffff)),
      );
      final changed = board.replaceNode(tinted);
      _record(changed, renderer);
      expect(
        renderer.backdropGenerations,
        3,
        reason: 'Only the later glass depends on the edited first material.',
      );
      final moved = changed.replaceNode(second.movedTo(const Vec2(22, 20)));
      _record(moved, renderer);
      expect(
        renderer.backdropGenerations,
        3,
        reason: 'Small move stays in overscan.',
      );
      expect(renderer.surfaceGenerations, 2);
      _record(
        moved.replaceNode(second.copyWith(size: const Size2(90, 75))),
        renderer,
      );
      expect(renderer.surfaceGenerations, 3);
      expect(renderer.bytes, lessThanOrEqualTo(renderer.byteLimit));
    },
  );

  test('hidden last material releases caches and showing it rebuilds', () {
    final renderer = DocumentGlassRenderer();
    addTearDown(renderer.dispose);
    final node = _glass('glass');
    final board = _board([node]);
    _record(board, renderer);
    expect(renderer.bytes, greaterThan(0));
    _record(board.replaceNode(node.withLayerState(visible: false)), renderer);
    expect(renderer.bytes, 0);
    _record(board, renderer);
    expect(renderer.lastError, isNull);
    expect(renderer.bytes, greaterThan(0));
    renderer.dispose();
    renderer.dispose();
    expect(renderer.bytes, 0);
  });

  test(
    'off-artboard or zero opacity glass allocates no oversized surfaces',
    () {
      final renderer = DocumentGlassRenderer(exporting: true);
      addTearDown(renderer.dispose);
      final huge = _glass('huge').copyWith(size: const Size2(20000, 20000));
      _record(_board([huge.movedTo(const Vec2(300, 300))]), renderer);
      expect(renderer.bytes, 0);
      _record(_board([huge.copyWith(fill: const ArgbColor(0))]), renderer);
      expect(renderer.bytes, 0);
      expect(renderer.surfaceGenerations, 0);
    },
  );

  test('admission failure clears derivatives and next scene can recover', () {
    final renderer = DocumentGlassRenderer(exporting: true);
    addTearDown(renderer.dispose);
    final board = _board([_glass('glass')]);
    _record(board, renderer);
    expect(
      () => _record(board, renderer, demand: 128),
      throwsA(isA<GlassRasterLimit>()),
    );
    expect(renderer.lastError, isA<GlassRasterLimit>());
    expect(renderer.bytes, 0);
    _record(board, renderer);
    expect(renderer.lastError, isNull);
    expect(renderer.bytes, greaterThan(0));
  });

  test(
    'preview records an explicit error without retaining failed textures',
    () {
      final renderer = DocumentGlassRenderer();
      addTearDown(renderer.dispose);
      final board = _board([_glass('glass')]);
      _record(board, renderer, demand: 128);
      expect(renderer.lastError, isA<GlassRasterLimit>());
      expect(renderer.bytes, 0);
      _record(board, renderer);
      expect(renderer.lastError, isNull);
    },
  );

  test(
    'PNG glass renders native blur and leaves the viewport cache untouched',
    () async {
      final renderer = DocumentGlassRenderer();
      addTearDown(renderer.dispose);
      final stripes = <DocumentNode>[
        for (var x = 0; x < 160; x += 8)
          RectangleNode(
            id: 'stripe$x',
            name: 'Stripe',
            position: Vec2(x.toDouble(), 0),
            size: const Size2(8, 120),
            fill: ArgbColor(x % 16 == 0 ? 0xffff0000 : 0xff0000ff),
          ),
      ];
      final board = _board([...stripes, _glass('glass')]);
      _record(board, renderer);
      final beforeBytes = renderer.bytes;
      final beforeGenerations = renderer.backdropGenerations;
      final sharp = await _png(board, scale: 2);
      final soft = await _png(
        board.replaceNode(
          _glass('glass', material: _neutral.copyWith(blur: 12)),
        ),
        scale: 2,
      );
      expect(soft.width, 320);
      expect(soft.height, 240);
      final sharpContrast =
          (_pixel(sharp.rgba, 136, 120, width: 320)[0] -
                  _pixel(sharp.rgba, 152, 120, width: 320)[0])
              .abs();
      final softContrast =
          (_pixel(soft.rgba, 136, 120, width: 320)[0] -
                  _pixel(soft.rgba, 152, 120, width: 320)[0])
              .abs();
      expect(sharpContrast, greaterThan(200));
      expect(softContrast, lessThan(40));
      expect(renderer.bytes, beforeBytes);
      expect(renderer.backdropGenerations, beforeGenerations);
    },
  );

  test(
    'PNG retains rotated glass geometry, transparency and tint alpha',
    () async {
      final glass =
          _glass(
            'glass',
            material: _neutral.copyWith(tint: const ArgbColor(0x80ff0000)),
          ).copyWith(
            position: const Vec2(60, 50),
            size: const Size2(40, 20),
            rotationRadians: math.pi / 2,
          );
      final result = await _png(_board([glass]));
      expect(_pixel(result.rgba, 80, 45)[0], 255);
      expect(_pixel(result.rgba, 80, 45)[3], closeTo(128, 1));
      expect(_pixel(result.rgba, 95, 60)[3], 0);
      expect(_pixel(result.rgba, 0, 0)[3], 0);
    },
  );

  test(
    'PNG glass text preserves vector counters instead of filling its box',
    () async {
      final text = TextNode(
        id: 'text',
        name: 'Text',
        position: const Vec2(25, 15),
        size: const Size2(110, 100),
        text: 'O',
        fontSize: 100,
        color: const ArgbColor(0xffffffff),
        glass: _neutral.copyWith(tint: const ArgbColor(0xffffffff)),
      );
      final outline = borderCanvasPath(textOutlineFor(text), evenOdd: false);
      final bounds = outline.getBounds();
      final center = bounds.center;
      expect(
        outline.contains(center),
        isFalse,
        reason: 'O has an inner counter.',
      );
      final result = await _png(_board([text]));
      expect(_pixel(result.rgba, center.dx.floor(), center.dy.floor())[3], 0);
      var opaqueGlyphPixels = 0;
      for (var y = bounds.top.ceil() + 2; y < bounds.bottom.floor() - 2; y++) {
        for (
          var x = bounds.left.ceil() + 2;
          x < bounds.right.floor() - 2;
          x++
        ) {
          if (outline.contains(ui.Offset(x + .5, y + .5)) &&
              _pixel(result.rgba, x, y)[3] == 255) {
            opaqueGlyphPixels++;
          }
        }
      }
      expect(opaqueGlyphPixels, greaterThan(500));
      expect(_pixel(result.rgba, 26, 16)[3], 0);
    },
  );

  test('backdrop demand is quantized once and reused within its bucket', () {
    final renderer = DocumentGlassRenderer();
    addTearDown(renderer.dispose);
    final board = _board([_glass('glass')]);
    final surface = GlassPathSurface(
      ui.Path()..addRect(const ui.Rect.fromLTWH(0, 0, 100, 80)),
    );
    addTearDown(surface.dispose);
    final reference = GlassBackdrop();
    addTearDown(reference.dispose);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final content = recorder.endRecording();
    addTearDown(content.dispose);
    reference.prepare(
      content,
      0,
      ui.RRect.fromRectAndRadius(
        const ui.Rect.fromLTWH(20, 20, 100, 80),
        ui.Radius.zero,
      ),
      _neutral,
      2,
    );
    _record(board, renderer, demand: 2);
    expect(renderer.lastError, isNull);
    expect(
      renderer.bytes,
      reference.bytes + surface.bytes,
      reason: 'Double quantization must not double the admitted backdrop area.',
    );
    final generations = renderer.sceneGenerations;
    final bytes = renderer.bytes;
    _record(board, renderer, demand: 1.5);
    expect(
      renderer.sceneGenerations,
      generations,
      reason: 'Raw demands in the same bucket share the retained scene.',
    );
    expect(renderer.bytes, bytes);
    _record(board, renderer, demand: 3);
    expect(renderer.sceneGenerations, generations + 1);
    expect(renderer.bytes, greaterThan(bytes));
  });

  test(
    'PNG refuses excessive glass resolution and next export remains usable',
    () async {
      final board = _board([_glass('glass')]);
      await expectLater(
        const FlutterPngDocumentEncoder().encode(board, scale: 30),
        throwsStateError,
      );
      final oversized = _board([
        _glass('glass').copyWith(size: const Size2(6000, 6000)),
      ]);
      await expectLater(
        const FlutterPngDocumentEncoder().encode(oversized),
        throwsA(isA<GlassRasterLimit>()),
      );
      final result = await _png(board);
      expect(result.width, 160);
      expect(result.height, 120);
    },
  );
}
