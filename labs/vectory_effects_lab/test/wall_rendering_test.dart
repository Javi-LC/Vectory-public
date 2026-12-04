import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_renderer.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';

void main() {
  test(
    'wall preserves orientation and concentrates the visible lower centre',
    () async {
      const bounds = Rect.fromLTWH(80, 40, 120, 120);
      final drawing = OuterShadowDrawing.compile(
        Path()..addRect(bounds),
        bounds,
        _wall(gap: 16, blur: 0),
      );
      addTearDown(drawing.dispose);
      final pixels = await _raster(drawing.draw);
      final centre = pixels.meanAlpha(const Rect.fromLTWH(132, 162, 16, 8));
      final side = pixels.meanAlpha(const Rect.fromLTWH(86, 162, 16, 8));
      expect(centre, greaterThan(25));
      expect(centre, greaterThan(side * 1.35));
      // Wall projection remains behind the source; it does not flatten or flip it.
      expect(
        pixels.meanAlpha(const Rect.fromLTWH(130, 70, 20, 20)),
        greaterThan(0),
      );
      expect(pixels.meanAlpha(const Rect.fromLTWH(130, 210, 20, 20)), 0);
    },
  );

  test(
    'wall zero gap has no external halo and a lifted object has soft tails',
    () async {
      const bounds = Rect.fromLTWH(80, 40, 120, 120);
      final touching = OuterShadowDrawing.compile(
        Path()..addRect(bounds),
        bounds,
        _wall(gap: 0),
      );
      final lifted = OuterShadowDrawing.compile(
        Path()..addRect(bounds),
        bounds,
        _wall(gap: 20),
      );
      addTearDown(touching.dispose);
      addTearDown(lifted.dispose);
      final flat = await _raster(touching.draw);
      final soft = await _raster(lifted.draw);
      expect(flat.meanAlpha(const Rect.fromLTWH(110, 162, 60, 40)), 0);
      final near = soft.meanAlpha(const Rect.fromLTWH(130, 174, 20, 6));
      final far = soft.meanAlpha(const Rect.fromLTWH(130, 234, 20, 6));
      expect(near, greaterThan(far * 2));
      expect(far, greaterThan(0));
      expect(lifted.bounds.bottom, greaterThan(touching.bounds.bottom));
    },
  );

  test('wall follows holes and the source gradient alpha', () async {
    const bounds = Rect.fromLTWH(80, 40, 120, 120);
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds)
      ..addRect(const Rect.fromLTWH(110, 70, 60, 60));
    final ring = OuterShadowDrawing.compile(path, bounds, _wall(blur: 0));
    addTearDown(ring.dispose);
    final pixels = await _raster(ring.draw);
    expect(pixels.meanAlpha(const Rect.fromLTWH(125, 95, 30, 20)), 0);
    expect(
      pixels.meanAlpha(const Rect.fromLTWH(125, 145, 30, 10)),
      greaterThan(0),
    );
    final alphaGradient = FillGradient(
      kind: GradientKind.linear,
      stops: const [
        GradientStop(0, ArgbColor(0xffffffff)),
        GradientStop(1, ArgbColor(0x00ffffff)),
      ],
    );
    final gradient = OuterShadowDrawing.compile(
      Path()..addRect(bounds),
      bounds,
      _wall(blur: 4),
      sourceGradient: alphaGradient,
    );
    addTearDown(gradient.dispose);
    final faded = await _raster(gradient.draw);
    expect(
      faded.meanAlpha(const Rect.fromLTWH(90, 150, 15, 15)),
      greaterThan(faded.meanAlpha(const Rect.fromLTWH(175, 150, 15, 15)) * 2),
    );
  });

  test('wall long penumbra follows direction symmetrically', () async {
    const bounds = Rect.fromLTWH(80, 40, 120, 120);
    Future<_Pixels> render(double angle) async {
      final drawing = OuterShadowDrawing.compile(
        Path()..addRRect(
          RRect.fromRectAndRadius(bounds, const Radius.circular(24)),
        ),
        bounds,
        _wall(gap: 16)
            .copyWith(wall: ShadowWallProjection(separation: 16, angle: angle)),
      );
      try {
        return await _raster(drawing.draw);
      } finally {
        drawing.dispose();
      }
    }

    final right = await render(45);
    final left = await render(-45);
    const rightTail = Rect.fromLTWH(200, 172, 20, 16);
    const leftTail = Rect.fromLTWH(60, 172, 20, 16);
    expect(
      right.meanAlpha(rightTail),
      greaterThan(right.meanAlpha(leftTail) * 3),
    );
    expect(left.meanAlpha(leftTail), closeTo(right.meanAlpha(rightTail), 1));
    expect(left.meanAlpha(rightTail), closeTo(right.meanAlpha(leftTail), 1));
  });

  test(
    'wall retained drawing, screen cache and PNG export share the reference',
    () async {
      final controller = EffectsLabController();
      final renderer = EffectsSceneRenderer();
      addTearDown(controller.dispose);
      addTearDown(renderer.dispose);
      final nodes = labScenes[LabScene.wall]!;
      void paint(Canvas canvas, {bool retained = true, double? scale}) =>
          renderer.paint(
            canvas,
            nodes,
            controller,
            LabBackground.transparent,
            checker: false,
            retained: retained,
            rasterScale: scale,
          );
      final reference = await _raster(
        (c) => paint(c, retained: false),
        width: 960,
        height: 640,
      );
      final retained = await _raster(paint, width: 960, height: 640);
      expect(retained.bytes, reference.bytes);
      final cached = await _raster(
        (c) => paint(c, scale: 1),
        width: 960,
        height: 640,
      );
      expect(renderer.rasterCache.entries, 4);
      // Premultiplied edge rounding is bounded, rather than hidden by empty pixels.
      var error = 0, samples = 0;
      for (var i = 0; i < reference.bytes.length; i += 4) {
        if (reference.bytes[i + 3] == 0 && cached.bytes[i + 3] == 0) continue;
        for (var channel = 0; channel < 4; channel++) {
          final a =
              reference.bytes[i + channel] *
              (channel == 3 ? 1 : reference.bytes[i + 3] / 255);
          final b =
              cached.bytes[i + channel] *
              (channel == 3 ? 1 : cached.bytes[i + 3] / 255);
          error += (a - b).abs().round();
          samples++;
        }
      }
      expect(error / samples, lessThan(.8));
      final png = await _encode(paint, width: 960, height: 640);
      final codec = await ui.instantiateImageCodec(png);
      try {
        final frame = await codec.getNextFrame();
        try {
          final raw = (await frame.image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          ))!;
          expect(raw.buffer.asUint8List(), reference.bytes);
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    },
  );

  test('wall rotates gradient alpha and preserves a concave cutout', () async {
    const bounds = Rect.fromLTWH(80, 40, 120, 120);
    final transform = Matrix4.identity()
      ..translateByDouble(140, 100, 0, 1)
      ..rotateZ(1.5707963267948966)
      ..translateByDouble(-140, -100, 0, 1);
    final drawing = OuterShadowDrawing.compile(
      Path()..addRect(bounds),
      bounds,
      _wall(blur: 0),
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
    expect(
      pixels.meanAlpha(const Rect.fromLTWH(120, 70, 40, 20)),
      greaterThan(0),
    );
    expect(pixels.meanAlpha(const Rect.fromLTWH(120, 135, 40, 20)), 0);
    final concave = Path()
      ..moveTo(80, 40)
      ..lineTo(200, 40)
      ..lineTo(200, 85)
      ..lineTo(125, 85)
      ..lineTo(125, 160)
      ..lineTo(80, 160)
      ..close();
    final cutout = OuterShadowDrawing.compile(concave, bounds, _wall(blur: 0));
    addTearDown(cutout.dispose);
    final cut = await _raster(cutout.draw);
    expect(cut.meanAlpha(const Rect.fromLTWH(145, 120, 35, 20)), 0);
    expect(cut.meanAlpha(const Rect.fromLTWH(90, 120, 20, 20)), greaterThan(0));
  });

  test(
    'wall source fill opacity scales the uncovered shadow only once',
    () async {
      final controller = EffectsLabController();
      final renderer = EffectsSceneRenderer();
      addTearDown(controller.dispose);
      addTearDown(renderer.dispose);
      final node = RectangleNode(
        id: 'wall-card',
        name: 'Opacity',
        position: const Vec2(80, 40),
        size: const Size2(120, 120),
        fill: const ArgbColor(0xffffffff),
      );
      Future<_Pixels> render(RectangleNode node) => _raster(
        (canvas) => renderer.paint(
          canvas,
          [node],
          controller,
          LabBackground.transparent,
          checker: false,
        ),
      );
      final opaque = await render(node);
      final half = await render(
        node.copyWith(fill: const ArgbColor(0x80ffffff)),
      );
      final clear = await render(
        node.copyWith(fill: const ArgbColor(0x00ffffff)),
      );
      const outside = Rect.fromLTWH(125, 164, 30, 10);
      expect(opaque.meanAlpha(outside), greaterThan(5));
      expect(
        half.meanAlpha(outside) / opaque.meanAlpha(outside),
        closeTo(.5, .04),
      );
      expect(clear.meanAlpha(outside), 0);
    },
  );

  test('writes real-renderer wall comparison and separation evidence', () async {
    // A preview can be open in Windows Photos. Keep each evidence run isolated
    // instead of overwriting the file currently being reviewed.
    final folder = Directory(
      'build/shadow-evidence/wall-visual-${DateTime.now().millisecondsSinceEpoch}',
    );
    await folder.create(recursive: true);
    final controllers = <EffectsLabController>[];
    final renderers = <EffectsSceneRenderer>[];
    for (final kind in ShadowKind.values) {
      final controller = EffectsLabController();
      final renderer = EffectsSceneRenderer();
      controllers.add(controller);
      renderers.add(renderer);
      addTearDown(controller.dispose);
      addTearDown(renderer.dispose);
      for (final node in labScenes.values.expand((nodes) => nodes)) {
        controller.edit(node.id, 0);
        controller.preview(
          OuterShadow(
            kind: kind,
            color: const ArgbColor(0x70000000),
            blur: kind == ShadowKind.studio ? 32 : 24,
          ),
        );
        controller.commit();
      }
    }
    final scenes = [
      LabScene.rectangle,
      LabScene.text,
      LabScene.circle,
      LabScene.star,
    ];
    await File('${folder.path}/wall-comparison.png').writeAsBytes(
      await _encode(
        (canvas) {
          for (final (row, scene) in scenes.indexed) {
            for (var column = 0; column < 3; column++) {
              canvas.save();
              canvas.translate(column * 480.0, row * 320.0);
              canvas.scale(.5);
              renderers[column].paint(
                canvas,
                labScenes[scene]!,
                controllers[column],
                LabBackground.light,
              );
              _label(
                canvas,
                '${sceneName(scene)} · ${['Tradicional', 'Suelo', 'Pared'][column]}',
              );
              canvas.restore();
            }
          }
        },
        width: 1440,
        height: 1280,
      ),
    );
    await File('${folder.path}/wall-scene.png').writeAsBytes(
      await _encode(
        (canvas) {
          renderers[2].paint(
            canvas,
            labScenes[LabScene.wall]!,
            controllers[2],
            LabBackground.light,
          );
        },
        width: 960,
        height: 640,
      ),
    );
    await File('${folder.path}/wall-circle.png').writeAsBytes(
      await _encode(
        (canvas) {
          renderers[2].paint(
            canvas,
            labScenes[LabScene.circle]!,
            controllers[2],
            LabBackground.light,
          );
          _label(canvas, 'Pared · penumbra amplia');
        },
        width: 960,
        height: 640,
      ),
    );
    expect(
      File('${folder.path}/wall-scene.png').lengthSync(),
      greaterThan(1000),
    );
    // ignore: avoid_print
    print('WALL_VISUAL_EVIDENCE=${folder.absolute.path}');
  });
}

OuterShadow _wall({double gap = 12, double blur = 24}) => OuterShadow(
  kind: ShadowKind.wall,
  wall: ShadowWallProjection(separation: gap),
  color: const ArgbColor(0x90000000),
  blur: blur,
);

void _label(Canvas canvas, String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        color: Color(0xff24242a),
        fontSize: 24,
        fontFamily: 'Inter',
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, const Offset(24, 20));
  painter.dispose();
}

final class _Pixels {
  _Pixels(this.bytes, this.width);
  final Uint8List bytes;
  final int width;
  double meanAlpha(Rect rect) {
    var sum = 0, count = 0;
    for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
      for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
        sum += bytes[(y * width + x) * 4 + 3];
        count++;
      }
    }
    return sum / count;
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
      final raw = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      return _Pixels(raw.buffer.asUint8List(), width);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

Future<Uint8List> _encode(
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
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}
