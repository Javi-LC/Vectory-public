import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_renderer.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';
import 'package:vectory_effects_lab/shadow_raster_cache.dart';

void main() {
  test(
    'culling retains a visible shadow when its source is outside the viewport',
    () async {
      final controller = EffectsLabController();
      controller.edit('rectangle', 0);
      controller.preview(_studio());
      controller.commit();
      final renderer = EffectsSceneRenderer();
      const node = RectangleNode(
        id: 'rectangle',
        name: 'Outside',
        position: Vec2(100, 50),
        size: Size2(120, 100),
        fill: ArgbColor(0xffaa7733),
      );
      const viewport = Rect.fromLTWH(115, 180, 90, 55);
      try {
        final reference = await _pixels(
          (c) {
            c.clipRect(viewport);
            renderer.paint(
              c,
              [node],
              controller,
              LabBackground.transparent,
              checker: false,
              retained: false,
            );
          },
          400,
          400,
        );
        final culled = await _pixels(
          (c) => renderer.paint(
            c,
            [node],
            controller,
            LabBackground.transparent,
            checker: false,
            visibleBounds: viewport,
          ),
          400,
          400,
        );
        expect(culled, reference);
        expect(culled.where((v) => v > 0), isNotEmpty);
        await _pixels(
          (c) => renderer.paint(
            c,
            [node],
            controller,
            LabBackground.transparent,
            checker: false,
            visibleBounds: viewport,
            rasterScale: 2,
          ),
          400,
          400,
        );
        expect(renderer.rasterCache.entries, 1);
        await _pixels(
          (c) => renderer.paint(
            c,
            [node],
            controller,
            LabBackground.transparent,
            checker: false,
            visibleBounds: const Rect.fromLTWH(600, 500, 80, 80),
            rasterScale: 2,
          ),
          400,
          400,
        );
        expect(renderer.rasterCache.entries, 0);
        expect(renderer.rasterCache.bytes, 0);
      } finally {
        renderer.dispose();
        controller.dispose();
      }
    },
  );

  test(
    'local geometry compilation agrees with independent world projection',
    () async {
      final controller = EffectsLabController();
      final shadow = _studio();
      controller.edit('rectangle', 0);
      controller.preview(shadow);
      controller.commit();
      const node = RectangleNode(
        id: 'rectangle',
        name: 'World',
        position: Vec2(120.3, 70.7),
        size: Size2(120, 100),
        rotationRadians: math.pi / 5,
        fill: ArgbColor(0xffaa7733),
        cornerRadii: CornerRadii.all(12),
      );
      final transform = Matrix4.identity()
        ..translateByDouble(node.center.x, node.center.y, 0, 1)
        ..rotateZ(node.rotationRadians)
        ..translateByDouble(-node.center.x, -node.center.y, 0, 1);
      final drawing = OuterShadowDrawing.compile(
        nodeEffectOutline(node, TextBorderTarget.glyphs),
        const Rect.fromLTWH(120.3, 70.7, 120, 100),
        shadow,
        sourceTransform: transform.storage,
      );
      final renderer = EffectsSceneRenderer();
      try {
        final independent = await _pixels(
          (c) {
            drawing.draw(c);
            paintDocumentNode(c, node);
          },
          500,
          500,
        );
        final local = await _pixels(
          (c) => renderer.paint(
            c,
            [node],
            controller,
            LabBackground.transparent,
            checker: false,
          ),
          500,
          500,
        );
        var error = 0;
        for (var i = 0; i < local.length; i++) {
          error += (local[i] - independent[i]).abs();
        }
        expect(error / local.length, lessThan(.1));
      } finally {
        renderer.dispose();
        drawing.dispose();
        controller.dispose();
      }
    },
  );

  test(
    'translated identical geometry shares effects and distinct masks do not',
    () async {
      final controller = EffectsLabController();
      final renderer = EffectsSceneRenderer();
      try {
        for (final n in labScenes[LabScene.stress]!) {
          controller.edit(n.id, 0);
          controller.preview(_studio());
          controller.commit();
        }
        await _pixels(
          (c) => renderer.paint(
            c,
            labScenes[LabScene.stress]!,
            controller,
            LabBackground.light,
            checker: false,
            rasterScale: 2,
          ),
          960,
          640,
        );
        expect(renderer.entries, 1);
        expect(renderer.rasterCache.entries, 1);
        expect(renderer.rasterCache.misses, 1);
        expect(renderer.rasterCache.hits, 63);
        final nodes = labScenes[LabScene.stress]!
            .take(5)
            .cast<RectangleNode>()
            .toList();
        nodes[1] = nodes[1].copyWith(rotationRadians: math.pi / 4);
        nodes[2] = nodes[2].copyWith(fill: const ArgbColor(0x88ffffff));
        nodes[3] = nodes[3].copyWith(cornerRadii: const CornerRadii.all(20));
        nodes[4] = nodes[4].copyWith(
          gradient: FillGradient(
            kind: GradientKind.linear,
            stops: const [
              GradientStop(0, ArgbColor(0xffffffff)),
              GradientStop(1, ArgbColor(0x00ffffff)),
            ],
          ),
        );
        await _pixels(
          (c) => renderer.paint(
            c,
            nodes,
            controller,
            LabBackground.light,
            checker: false,
            rasterScale: 2,
          ),
          960,
          640,
        );
        expect(renderer.entries, 5);
        expect(renderer.rasterCache.entries, 5);
      } finally {
        renderer.dispose();
        controller.dispose();
      }
    },
  );

  test(
    'screen derivatives preserve holes and spatial alpha across zoom',
    () async {
      const bounds = Rect.fromLTWH(140.3, 70.7, 120, 120);
      final source = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(bounds)
        ..addOval(const Rect.fromLTWH(175.3, 100.7, 45, 60));
      for (final blur in [0.0, 32.0, 128.0]) {
        final drawing = OuterShadowDrawing.compile(
          source,
          bounds,
          _studio(blur: blur),
          sourceGradient: FillGradient(
            kind: GradientKind.linear,
            angle: 25,
            stops: const [
              GradientStop(0, ArgbColor(0xffffffff)),
              GradientStop(1, ArgbColor(0x00ffffff)),
            ],
          ),
        );
        final cache = ShadowRasterCache(byteLimit: 96 * 1024 * 1024);
        try {
          for (final scale
              in blur == 128 ? [0.7, 1.25] : [0.7, 1.0, 1.25, 2.0, 4.0]) {
            void base(Canvas canvas) {
              canvas.drawColor(const Color(0xffe0d0c0), BlendMode.src);
              canvas.translate(11.3, 9.7);
              canvas.scale(scale);
            }

            final side = (700 * scale).ceil();
            final reference = await _pixels(
              (canvas) {
                base(canvas);
                drawing.draw(canvas);
              },
              side,
              side,
            );
            final cached = await _pixels(
              (canvas) {
                base(canvas);
                expect(cache.draw(canvas, drawing, scale), isTrue);
              },
              side,
              side,
            );
            var error = 0;
            for (var i = 0; i < reference.length; i++) {
              error += (reference[i] - cached[i]).abs();
            }
            // Includes hard counters, translucent source, fractional pan and max blur.
            // Bilinear resampling is compared against independently rasterized commands.
            expect(
              error / reference.length,
              lessThan(0.7),
              reason: 'blur=$blur zoom=$scale',
            );
            expect(cache.bytes, lessThanOrEqualTo(cache.byteLimit));
          }
        } finally {
          cache.dispose();
          drawing.dispose();
        }
      }
    },
  );

  test(
    'budget refusal uses full vector quality without allocation churn',
    () async {
      final controller = EffectsLabController();
      controller.edit('rectangle', 0);
      controller.preview(_studio());
      controller.commit();
      final renderer = EffectsSceneRenderer(rasterByteLimit: 1024);
      try {
        void paint(Canvas canvas, double? scale) => renderer.paint(
          canvas,
          labScenes[LabScene.rectangle]!,
          controller,
          LabBackground.light,
          checker: false,
          rasterScale: scale,
        );
        final reference = await _pixels((c) => paint(c, null), 960, 640);
        for (var i = 0; i < 3; i++) {
          expect(await _pixels((c) => paint(c, 2), 960, 640), reference);
        }
        expect(renderer.rasterCache.bytes, 0);
        expect(renderer.rasterCache.misses, 0);
        expect(renderer.rasterCache.bypasses, 3);
      } finally {
        renderer.dispose();
        controller.dispose();
      }
    },
  );

  test(
    'only the edited derivative changes; PNG path uses vector commands',
    () async {
      final controller = EffectsLabController();
      for (final n in labScenes[LabScene.combined]!) {
        controller.edit(n.id, 0);
        controller.preview(_studio());
        controller.commit();
      }
      final renderer = EffectsSceneRenderer();
      try {
        void paint(Canvas c, double? scale) => renderer.paint(
          c,
          labScenes[LabScene.combined]!,
          controller,
          LabBackground.transparent,
          checker: false,
          rasterScale: scale,
        );
        await _pixels((c) => paint(c, 1), 960, 640);
        expect(renderer.rasterCache.entries, 3);
        expect(renderer.rasterCache.misses, 3);
        controller.edit('combined-text', 0);
        controller.preview(
          _studio().copyWith(projection: ShadowProjection(angle: 15)),
        );
        controller.commit();
        await _pixels((c) => paint(c, 1), 960, 640);
        expect(renderer.rasterCache.entries, 3);
        expect(renderer.rasterCache.misses, 4);
        expect(renderer.rasterCache.hits, 2);
        final beforeExport = renderer.rasterCache.hits;
        final exported = await _pixels((c) => paint(c, null), 960, 640);
        final reference = EffectsSceneRenderer();
        try {
          final fresh = await _pixels(
            (c) => reference.paint(
              c,
              labScenes[LabScene.combined]!,
              controller,
              LabBackground.transparent,
              checker: false,
              retained: false,
            ),
            960,
            640,
          );
          expect(exported, fresh);
          expect(renderer.rasterCache.hits, beforeExport);
        } finally {
          reference.dispose();
        }
        controller.edit('combined-text', 0);
        controller.preview(
          _studio().copyWith(projection: ShadowProjection(angle: -15)),
        );
        await _pixels((c) => paint(c, 1), 960, 640);
        expect(renderer.rasterCache.entries, 2);
        expect(renderer.rasterCache.misses, 4);
      } finally {
        renderer.dispose();
        controller.dispose();
      }
      expect(renderer.cacheBytes, 0);
      expect(renderer.rasterCache.entries, 0);
    },
  );

  test(
    'zoom replaces insufficient derivatives and reuses higher resolution',
    () async {
      const bounds = Rect.fromLTWH(50, 10, 100, 120);
      final drawing = OuterShadowDrawing.compile(
        Path()..addRect(bounds),
        bounds,
        _studio(),
      );
      final cache = ShadowRasterCache(byteLimit: 8 * 1024 * 1024);
      try {
        for (final scale in [0.7, 1.0, 0.9, 2.0, 0.5]) {
          await _pixels(
            (c) {
              expect(cache.draw(c, drawing, scale), isTrue);
            },
            320,
            320,
          );
          expect(cache.entries, 1);
        }
        expect(cache.misses, 4);
        expect(cache.hits, 1);
      } finally {
        cache.dispose();
        drawing.dispose();
      }
      expect(cache.bytes, 0);
    },
  );
}

OuterShadow _studio({double blur = 32}) => OuterShadow(
  kind: ShadowKind.studio,
  blur: blur,
  color: const ArgbColor(0xb3000000),
  projection: ShadowProjection(length: 96, elevation: 2),
);

Future<Uint8List> _pixels(
  void Function(Canvas) paint,
  int width,
  int height,
) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}
