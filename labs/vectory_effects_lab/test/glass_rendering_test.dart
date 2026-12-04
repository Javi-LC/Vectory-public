import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/glass_lab_renderer.dart';

Future<ui.FragmentProgram> program() =>
    ui.FragmentProgram.fromAsset('packages/vectory/shaders/liquid_glass.frag');
ui.Picture stripes({int alpha = 255}) {
  final r = ui.PictureRecorder();
  final c = Canvas(r);
  for (var x = 0; x < 320; x += 8) {
    c.drawRect(
      Rect.fromLTWH(x.toDouble(), 0, 8, 240),
      Paint()
        ..color = Color.fromARGB(
          alpha,
          x % 16 == 0 ? 255 : 0,
          0,
          x % 16 == 0 ? 0 : 255,
        ),
    );
  }
  return r.endRecording();
}

Future<Uint8List> raster(
  void Function(Canvas) paint, {
  int width = 320,
  int height = 240,
}) async {
  final r = ui.PictureRecorder();
  paint(Canvas(r));
  final picture = r.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      return (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

int pixel(Uint8List raw, int x, int y, int channel) =>
    raw[(y * 320 + x) * 4 + channel];
void main() {
  test(
    'glass replacement accounts for old textures and preserves admitted cache',
    () {
      final cache = GlassBackdrop(byteLimit: 1100000);
      addTearDown(cache.dispose);
      final picture = stripes();
      addTearDown(picture.dispose);
      final form = RRect.fromRectAndRadius(
        const Rect.fromLTWH(64, 32, 192, 160),
        const Radius.circular(24),
      );
      final material = GlassMaterial(blur: 0, refraction: 0);
      cache.prepare(picture, 0, form, material, 1);
      final first = cache.sharp;
      expect(
        () => cache.prepare(picture, 1, form, material, 1.5),
        throwsA(isA<GlassRasterLimit>()),
      );
      expect(cache.sharp, same(first));
      expect(cache.generations, 1);
      cache.prepare(picture, 0, form, material, 1);
      expect(cache.hits, 1);
      expect(
        () => cache.prepare(
          picture,
          0,
          RRect.fromRectAndCorners(
            form.outerRect,
            topLeft: const Radius.circular(3),
          ),
          material,
          1,
        ),
        throwsArgumentError,
      );
    },
  );
  test(
    'glass neutral material preserves backdrop RGB and alpha exactly once',
    () async {
      final draw = GlassMaterialDrawing(await program()),
          cache = GlassBackdrop();
      addTearDown(draw.dispose);
      addTearDown(cache.dispose);
      final content = stripes(alpha: 128);
      addTearDown(content.dispose);
      final shape = RRect.fromRectAndRadius(
        const Rect.fromLTWH(64, 32, 192, 160),
        const Radius.circular(24),
      );
      final m = GlassMaterial(
        blur: 0,
        refraction: 0,
        reflection: 0,
        tint: const ArgbColor(0),
      );
      cache.prepare(content, 0, shape, m, 1);
      final raw = await raster((c) {
        c.drawPicture(content);
        draw.draw(c, shape, m, cache);
      });
      for (final x in [80, 88, 136, 144, 192, 200]) {
        expect(
          pixel(raw, x, 100, 3),
          closeTo(128, 1),
          reason: 'The backdrop must not be composited a second time.',
        );
        expect(pixel(raw, x, 100, 0), x % 16 == 0 ? 255 : 0);
        expect(pixel(raw, x, 100, 2), x % 16 == 0 ? 0 : 255);
      }
    },
  );
  test(
    'glass blur reduces centre contrast and refraction changes only bevel',
    () async {
      final draw = GlassMaterialDrawing(await program()),
          cache = GlassBackdrop();
      addTearDown(draw.dispose);
      addTearDown(cache.dispose);
      final content = stripes();
      addTearDown(content.dispose);
      final shape = RRect.fromRectAndRadius(
        const Rect.fromLTWH(64, 32, 192, 160),
        const Radius.circular(24),
      );
      final plain = GlassMaterial(
        blur: 0,
        refraction: 0,
        reflection: 0,
        tint: const ArgbColor(0),
      );
      Future<Uint8List> render(GlassMaterial m) async {
        cache.prepare(content, 0, shape, m, 1);
        return raster((c) {
          c.drawPicture(content);
          draw.draw(c, shape, m, cache);
        });
      }

      final sharp = await render(plain),
          soft = await render(plain.copyWith(blur: 12));
      expect(
        (pixel(soft, 136, 100, 0) - pixel(soft, 144, 100, 0)).abs(),
        lessThan(40),
      );
      final refracted = await render(plain.copyWith(refraction: 12));
      var changed = 0;
      for (var y = 72; y < 150; y++) {
        for (var x = 66; x < 86; x++) {
          if ((pixel(refracted, x, y, 0) - pixel(sharp, x, y, 0)).abs() > 20) {
            changed++;
          }
        }
      }
      expect(changed, greaterThan(400));
      expect(pixel(refracted, 136, 100, 0), pixel(sharp, 136, 100, 0));
      expect(pixel(refracted, 40, 100, 0), pixel(sharp, 40, 100, 0));
    },
  );
  test(
    'glass backdrop invalidates by content, blur, resolution and support',
    () {
      final cache = GlassBackdrop();
      addTearDown(cache.dispose);
      final content = stripes();
      addTearDown(content.dispose);
      final shape = RRect.fromRectAndRadius(
        const Rect.fromLTWH(64, 32, 192, 160),
        const Radius.circular(24),
      );
      final m = GlassMaterial.regular;
      cache.prepare(content, 0, shape, m, 1);
      expect(cache.generations, 1);
      cache.prepare(
        content,
        0,
        shape.shift(const Offset(8, 8)),
        m.copyWith(reflection: .2, tint: const ArgbColor(0x8800ff00)),
        1,
      );
      expect(cache.generations, 1);
      expect(cache.hits, 1);
      cache.prepare(content, 1, shape, m, 1);
      expect(cache.generations, 2);
      cache.prepare(content, 1, shape, m.copyWith(blur: 14), 1);
      expect(cache.generations, 3);
      cache.prepare(content, 1, shape, m, 1.5);
      expect(cache.scale, greaterThanOrEqualTo(1.5));
      expect(cache.generations, 4);
      cache.prepare(content, 1, shape.shift(const Offset(100, 0)), m, 1.5);
      expect(cache.generations, 5);
      final count = cache.generations;
      expect(
        () => cache.prepare(content, 1, shape, m, 64),
        throwsA(isA<GlassRasterLimit>()),
      );
      expect(cache.generations, count);
      expect(cache.bytes, lessThan(48 * 1024 * 1024));
      cache.dispose();
      expect(cache.bytes, 0);
    },
  );
  test('glass empty backdrop has only material tint and highlights, not opaque black', () async {
    final draw = GlassMaterialDrawing(await program()), cache = GlassBackdrop();
    addTearDown(draw.dispose);
    addTearDown(cache.dispose);
    final recorder = ui.PictureRecorder();
    Canvas(recorder);
    final content = recorder.endRecording();
    addTearDown(content.dispose);
    final shape = RRect.fromRectAndRadius(
      const Rect.fromLTWH(64, 32, 192, 160),
      const Radius.circular(24),
    );
    final m = GlassMaterial(
      blur: 12,
      refraction: 12,
      reflection: 0,
      tint: const ArgbColor(0x40ffffff),
    );
    cache.prepare(content, 0, shape, m, 1);
    final raw = await raster((c) => draw.draw(c, shape, m, cache));
    expect(pixel(raw, 136, 100, 3), closeTo(64, 1));
    expect(pixel(raw, 136, 100, 0), 255);
    expect(pixel(raw, 20, 100, 3), 0);
  });
  test('writes glass reference gallery with actual shaders and native blur', () async {
    final renderer = GlassLabRenderer(await program());
    addTearDown(renderer.dispose);
    final folder = Directory(
      'build/shadow-evidence/glass-visual-${DateTime.now().millisecondsSinceEpoch}',
    );
    await folder.create(recursive: true);
    Future<void> save(
      String name,
      GlassShape shape,
      GlassMaterial material,
      GlassBackground background,
    ) async {
      final recorder = ui.PictureRecorder();
      renderer.paint(
        Canvas(recorder),
        material: material,
        shape: shape,
        background: background,
        strict: true,
      );
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(960, 640);
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await File('${folder.path}/$name.png')
              .writeAsBytes(bytes.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    }

    await save(
      'glass-regular',
      GlassShape.card,
      GlassMaterial.regular,
      GlassBackground.colors,
    );
    await save(
      'glass-clear',
      GlassShape.capsule,
      GlassMaterial.clear,
      GlassBackground.colors,
    );
    await save(
      'glass-text',
      GlassShape.card,
      GlassMaterial.regular,
      GlassBackground.text,
    );
    await save(
      'glass-dark',
      GlassShape.circle,
      GlassMaterial.clear,
      GlassBackground.dark,
    );
    final preparations = renderer.backdrop.generations;
    for (var i = 0; i < 60; i++) {
      final recorder = ui.PictureRecorder();
      renderer.paint(
        Canvas(recorder),
        material: GlassMaterial.clear,
        shape: GlassShape.circle,
        background: GlassBackground.dark,
        movement: i / 10,
        light: Offset(1, .2),
        strict: true,
      );
      recorder.endRecording().dispose();
    }
    expect(
      renderer.backdrop.generations,
      preparations,
      reason: 'Animated backdrop translation and light should reuse textures.',
    );
    // ignore: avoid_print
    print('GLASS_VISUAL_EVIDENCE=${folder.absolute.path}');
  });
}
