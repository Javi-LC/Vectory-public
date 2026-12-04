import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory/src/rendering/studio_shadow.dart';
import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_renderer.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';

void main() {
  test('studio contact is dense and the distant penumbra is softer', () async {
    const bounds = Rect.fromLTWH(80, 40, 120, 120);
    final drawing = OuterShadowDrawing.compile(
      Path()..addRect(bounds),
      bounds,
      _studio(),
    );
    addTearDown(drawing.dispose);
    final pixels = await _raster(drawing.draw);
    final contact = pixels.meanAlpha(const Rect.fromLTWH(130, 164, 20, 12));
    final distant = pixels.meanAlpha(const Rect.fromLTWH(130, 238, 20, 12));
    expect(contact, greaterThan(20));
    expect(distant, greaterThan(0));
    expect(contact, greaterThan(distant * 1.3));
    // Compare two fully covered interiors, rather than an antialiased edge.
    final sideInterior = pixels.meanAlpha(const Rect.fromLTWH(89, 164, 20, 12));
    expect(contact, greaterThan(sideInterior * 1.05));
    expect(pixels.meanAlpha(const Rect.fromLTWH(115, 65, 40, 25)), 0);
    expect(
      pixels.meanAlpha(const Rect.fromLTWH(68, 174, 8, 16)),
      lessThan(contact),
    );
    // Both tails and antialiased/blurred edges contain intermediate coverage.
    expect(
      pixels.bytes.where((v) => v > 0 && v < 100).length,
      greaterThan(200),
    );
  });

  test('hard projection preserves holes and a concave source', () async {
    const bounds = Rect.fromLTWH(60, 30, 200, 140);
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds)
      ..addRect(const Rect.fromLTWH(105, 62, 110, 76));
    final drawing = OuterShadowDrawing.compile(ring, bounds, _studio(blur: 0));
    addTearDown(drawing.dispose);
    final pixels = await _raster(drawing.draw, width: 400, height: 400);
    expect(_hasInteriorTransparentGap(pixels, drawing.bounds), isTrue);

    final concave = Path()
      ..moveTo(60, 30)
      ..lineTo(260, 30)
      ..lineTo(260, 78)
      ..lineTo(120, 78)
      ..lineTo(120, 170)
      ..lineTo(60, 170)
      ..close();
    final concaveDrawing = OuterShadowDrawing.compile(
      concave,
      bounds,
      _studio(blur: 0),
    );
    addTearDown(concaveDrawing.dispose);
    final concavePixels = await _raster(
      concaveDrawing.draw,
      width: 400,
      height: 400,
    );
    final rectangular = OuterShadowDrawing.compile(
      Path()..addRect(bounds),
      bounds,
      _studio(blur: 0),
    );
    addTearDown(rectangular.dispose);
    final rectangularPixels = await _raster(
      rectangular.draw,
      width: 400,
      height: 400,
    );
    expect(concavePixels.alphaMass, greaterThan(0));
    expect(concavePixels.alphaMass, lessThan(rectangularPixels.alphaMass * .8));
  });

  test('empty and zero height geometry draws no pixels', () async {
    for (final (path, bounds) in [
      (Path(), Rect.zero),
      (
        Path()..addRect(const Rect.fromLTWH(80, 100, 120, 0)),
        const Rect.fromLTWH(80, 100, 120, 0),
      ),
      (
        Path()..addRect(const Rect.fromLTWH(100, 40, 0, 120)),
        const Rect.fromLTWH(100, 40, 0, 120),
      ),
    ]) {
      final drawing = OuterShadowDrawing.compile(path, bounds, _studio());
      addTearDown(drawing.dispose);
      expect((await _raster(drawing.draw)).alphaMass, 0);
    }
  });

  test('source gradient alpha affects the projected silhouette', () async {
    const bounds = Rect.fromLTWH(80, 40, 120, 120);
    final gradient = FillGradient(
      kind: GradientKind.linear,
      stops: const [
        GradientStop(0, ArgbColor(0xffffffff)),
        GradientStop(1, ArgbColor(0x00ffffff)),
      ],
    );
    final drawing = OuterShadowDrawing.compile(
      Path()..addRect(bounds),
      bounds,
      _studio(blur: 8),
      sourceGradient: gradient,
    );
    addTearDown(drawing.dispose);
    final pixels = await _raster(drawing.draw);
    expect(
      pixels.meanAlpha(const Rect.fromLTWH(88, 178, 20, 36)),
      greaterThan(pixels.meanAlpha(const Rect.fromLTWH(172, 178, 20, 36)) * 2),
    );
    final clear = OuterShadowDrawing.compile(
      Path()..addRect(bounds),
      bounds,
      _studio(),
      sourceGradient: FillGradient(
        kind: GradientKind.radial,
        stops: const [
          GradientStop(0, ArgbColor(0x00ffffff)),
          GradientStop(1, ArgbColor(0x00000000)),
        ],
      ),
    );
    addTearDown(clear.dispose);
    expect((await _raster(clear.draw)).alphaMass, 0);
  });

  test(
    'a rotated source carries its gradient alpha into world projection',
    () async {
      const bounds = Rect.fromLTWH(80, 40, 120, 120);
      final transform = Matrix4.identity()
        ..translateByDouble(140, 100, 0, 1)
        ..rotateZ(math.pi / 2)
        ..translateByDouble(-140, -100, 0, 1);
      final drawing = OuterShadowDrawing.compile(
        Path()..addRect(bounds),
        bounds,
        _studio(blur: 0),
        sourceFillBounds: bounds,
        sourceTransform: transform.storage,
        sourceGradient: FillGradient(
          kind: GradientKind.linear,
          stops: const [
            GradientStop(0, ArgbColor(0xffffffff)),
            GradientStop(.49, ArgbColor(0xffffffff)),
            GradientStop(.51, ArgbColor(0x00ffffff)),
            GradientStop(1, ArgbColor(0x00ffffff)),
          ],
        ),
      );
      addTearDown(drawing.dispose);
      final pixels = await _raster(drawing.draw);
      expect(pixels.meanAlpha(const Rect.fromLTWH(118, 176, 44, 12)), 0);
      expect(
        pixels.meanAlpha(const Rect.fromLTWH(118, 242, 44, 12)),
        greaterThan(10),
      );
    },
  );

  test('rotated gradient defaults use the untransformed fill bounds', () async {
    const bounds = Rect.fromLTWH(40, 30, 160, 80);
    final source = Path()..addRect(bounds);
    final transform = Matrix4.identity()
      ..translateByDouble(120, 70, 0, 1)
      ..rotateZ(math.pi / 4)
      ..translateByDouble(-120, -70, 0, 1);
    final gradient = FillGradient(
      kind: GradientKind.linear,
      stops: const [
        GradientStop(0, ArgbColor(0xffffffff)),
        GradientStop(1, ArgbColor(0x00ffffff)),
      ],
    );
    final explicit = OuterShadowDrawing.compile(
      source,
      bounds,
      _studio(),
      sourceGradient: gradient,
      sourceTransform: transform.storage,
      sourceFillBounds: bounds,
    );
    final implicit = OuterShadowDrawing.compile(
      source,
      bounds,
      _studio(),
      sourceGradient: gradient,
      sourceTransform: transform.storage,
    );
    final direct = StudioShadowDrawing.compile(
      source,
      _studio(),
      sourceGradient: gradient,
      sourceTransform: transform.storage,
    );
    addTearDown(explicit.dispose);
    addTearDown(implicit.dispose);
    addTearDown(direct.dispose);
    final reference = await _raster(explicit.draw);
    expect(reference.alphaMass, greaterThan(0));
    expect((await _raster(implicit.draw)).bytes, reference.bytes);
    expect((await _raster(direct.draw)).bytes, reference.bytes);
  });

  test('maximum softness bounds contain the whole angled projection', () async {
    const bounds = Rect.fromLTWH(220, 120, 200, 200);
    final drawing = OuterShadowDrawing.compile(
      Path()..addOval(bounds),
      bounds,
      _studio(blur: 128).copyWith(
        projection: ShadowProjection(length: 180, elevation: 32, angle: 55),
      ),
    );
    addTearDown(drawing.dispose);
    expect(drawing.bounds.isFinite, isTrue);
    final normal = await _raster(drawing.draw, width: 1200, height: 900);
    final clipped = await _raster(
      (canvas) {
        canvas.clipRect(drawing.bounds);
        drawing.draw(canvas);
      },
      width: 1200,
      height: 900,
    );
    expect(normal.alphaMass, greaterThan(0));
    expect(clipped.bytes, normal.bytes);
  });

  test('rotation and zoom preserve document-space shadow appearance', () async {
    const bounds = Rect.fromLTWH(90, 40, 100, 110);
    final drawing = OuterShadowDrawing.compile(
      Path()..addOval(bounds),
      bounds,
      _studio(),
    );
    addTearDown(drawing.dispose);
    final normal = await _raster(drawing.draw);
    final rotated = await _raster((canvas) {
      canvas.translate(320, 0);
      canvas.rotate(math.pi / 2);
      drawing.draw(canvas);
    });
    final zoomed = await _raster(
      (canvas) {
        canvas.scale(2);
        drawing.draw(canvas);
      },
      width: 640,
      height: 640,
    );
    var rotationError = 0.0, zoomError = 0.0;
    for (var y = 0; y < 320; y++) {
      for (var x = 0; x < 320; x++) {
        final alpha = normal.alpha(x, y);
        rotationError += (alpha - rotated.alpha(319 - y, x)).abs();
        final enlarged =
            (zoomed.alpha(x * 2, y * 2) +
                zoomed.alpha(x * 2 + 1, y * 2) +
                zoomed.alpha(x * 2, y * 2 + 1) +
                zoomed.alpha(x * 2 + 1, y * 2 + 1)) /
            4;
        zoomError += (alpha - enlarged).abs();
      }
    }
    expect(rotationError / (320 * 320), lessThan(2));
    expect(zoomError / (320 * 320), lessThan(2));
  });

  test('transparent source casts no studio shadow in the Lab', () async {
    final controller = EffectsLabController();
    addTearDown(controller.dispose);
    controller.edit('rectangle', 0);
    controller.preview(_studio());
    controller.commit();
    const node = RectangleNode(
      id: 'rectangle',
      name: 'Transparent',
      position: Vec2(100, 100),
      size: Size2(120, 100),
      fill: ArgbColor(0x00ffffff),
    );
    final renderer = EffectsSceneRenderer();
    addTearDown(renderer.dispose);
    final pixels = await _raster(
      (canvas) => renderer.paint(
        canvas,
        [node],
        controller,
        LabBackground.transparent,
        checker: false,
      ),
      width: 960,
      height: 640,
    );
    expect(pixels.alphaMass, 0);
  });

  test(
    'studio retained path and PNG export agree with fresh rendering',
    () async {
      final controller = EffectsLabController();
      addTearDown(controller.dispose);
      for (final node in labScenes[LabScene.combined]!) {
        controller.edit(node.id, 0);
        controller.preview(_studio());
        controller.commit();
      }
      final renderer = EffectsSceneRenderer();
      addTearDown(renderer.dispose);
      void paint(Canvas canvas, {bool retained = true}) => renderer.paint(
        canvas,
        labScenes[LabScene.combined]!,
        controller,
        LabBackground.transparent,
        checker: false,
        retained: retained,
      );
      final first = await _raster(paint, width: 960, height: 640);
      final warm = await _raster(paint, width: 960, height: 640);
      final fresh = await _raster(
        (canvas) => paint(canvas, retained: false),
        width: 960,
        height: 640,
      );
      expect(warm.bytes, first.bytes);
      expect(fresh.bytes, warm.bytes);
      expect(renderer.hits, greaterThanOrEqualTo(3));
      expect(renderer.entries, 3);
      final decodedPng = await _pngRoundtrip(paint, width: 960, height: 640);
      expect(decodedPng.bytes, warm.bytes);
    },
  );

  test('writes the deterministic studio/traditional visual evidence gallery', () async {
    final folder = Directory('build/shadow-evidence');
    await folder.create(recursive: true);
    final scenes = [
      LabScene.text,
      LabScene.rectangle,
      LabScene.circle,
      LabScene.star,
      LabScene.combined,
    ];
    final controllers = <EffectsLabController>[];
    final renderers = <EffectsSceneRenderer>[];
    for (final kind in ShadowKind.values) {
      final controller = EffectsLabController();
      controllers.add(controller);
      addTearDown(controller.dispose);
      for (final nodes in labScenes.values) {
        for (final node in nodes) {
          controller.edit(node.id, 0);
          controller.preview(
            OuterShadow(
              kind: kind,
              projection: ShadowProjection(),
              blur: kind == ShadowKind.studio ? 32 : 16,
            ),
          );
          controller.commit();
        }
      }
      final renderer = EffectsSceneRenderer();
      renderers.add(renderer);
      addTearDown(renderer.dispose);
    }
    await _writePng(
      File('${folder.path}/studio-vs-traditional.png'),
      (canvas) {
        for (final (row, scene) in scenes.indexed) {
          for (var column = 0; column < 2; column++) {
            canvas.save();
            canvas.translate(column * 480.0, row * 320.0);
            canvas.scale(.5);
            renderers[column].paint(
              canvas,
              labScenes[scene]!,
              controllers[column],
              LabBackground.light,
              checker: false,
            );
            final label = TextPainter(
              text: TextSpan(
                text:
                    '${sceneName(scene)} · ${column == 0 ? 'Tradicional' : 'Estudio'}',
                style: const TextStyle(
                  color: Color(0xff24242a),
                  fontSize: 24,
                  fontFamily: 'Inter',
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            label.paint(canvas, const Offset(24, 20));
            label.dispose();
            canvas.restore();
          }
        }
      },
      width: 960,
      height: scenes.length * 320,
    );
    for (final scene in scenes) {
      await _writePng(
        File('${folder.path}/studio-${scene.name}.png'),
        (canvas) {
          renderers[1].paint(
            canvas,
            labScenes[scene]!,
            controllers[1],
            LabBackground.light,
            checker: false,
          );
        },
        width: 960,
        height: 640,
      );
    }
    expect(
      File('${folder.path}/studio-vs-traditional.png').lengthSync(),
      greaterThan(1000),
    );
  });
}

OuterShadow _studio({double blur = 32}) => OuterShadow(
  kind: ShadowKind.studio,
  projection: ShadowProjection(length: 96, elevation: 2),
  color: const ArgbColor(0xb3000000),
  blur: blur,
  offset: const Vec2(0, 0),
);

bool _hasInteriorTransparentGap(_Pixels pixels, Rect bounds) {
  for (
    var y = bounds.top.ceil() + 2;
    y < math.min(bounds.bottom.floor() - 2, pixels.height);
    y++
  ) {
    final covered = <int>[
      for (
        var x = math.max(0, bounds.left.ceil());
        x < math.min(bounds.right.floor(), pixels.width);
        x++
      )
        if (pixels.alpha(x, y) > 10) x,
    ];
    if (covered.length < 20) continue;
    var gap = 0;
    for (var x = covered.first + 2; x < covered.last - 2; x++) {
      gap = pixels.alpha(x, y) == 0 ? gap + 1 : 0;
      if (gap >= 8) return true;
    }
  }
  return false;
}

final class _Pixels {
  const _Pixels(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width, height;
  int alpha(int x, int y) => bytes[(y * width + x) * 4 + 3];
  int get alphaMass {
    var sum = 0;
    for (var i = 3; i < bytes.length; i += 4) {
      sum += bytes[i];
    }
    return sum;
  }

  double meanAlpha(Rect rect) {
    var sum = 0, count = 0;
    for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
      for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
        sum += alpha(x, y);
        count++;
      }
    }
    return count == 0 ? 0 : sum / count;
  }
}

Future<_Pixels> _raster(
  void Function(Canvas) paint, {
  int width = 320,
  int height = 320,
}) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      return _Pixels(bytes.buffer.asUint8List(), width, height);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

Future<_Pixels> _pngRoundtrip(
  void Function(Canvas) paint, {
  required int width,
  required int height,
}) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final codec = await ui.instantiateImageCodec(png.buffer.asUint8List());
      try {
        final frame = await codec.getNextFrame();
        try {
          final bytes = (await frame.image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          ))!;
          return _Pixels(bytes.buffer.asUint8List(), width, height);
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

Future<void> _writePng(
  File file,
  void Function(Canvas) paint, {
  required int width,
  required int height,
}) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await file.writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}
