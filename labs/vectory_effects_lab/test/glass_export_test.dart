import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/glass_lab_export.dart';
import 'package:vectory_effects_lab/glass_lab_renderer.dart';

Future<ui.Image> decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

void main() {
  late ui.FragmentProgram program;
  setUpAll(() async {
    program = await ui.FragmentProgram.fromAsset(
      'packages/vectory/shaders/liquid_glass.frag',
    );
  });
  for (final size in GlassPngSize.values) {
    test(
      'PNG ${size.label}: maximum lens, long glyphs and separate cache',
      () async {
        final viewport = GlassLabRenderer(program);
        addTearDown(viewport.dispose);
        final recorder = ui.PictureRecorder();
        viewport.paint(
          ui.Canvas(recorder),
          material: GlassMaterial.regular,
          shape: GlassShape.text,
          text: 'GLASS',
          strict: true,
        );
        recorder.endRecording().dispose();
        final sharp = viewport.backdrop.sharp;
        final generations = viewport.backdrop.generations;
        final bounds = viewport.backdrop.bounds;
        final bytes = viewport.backdrop.bytes;
        final png = await renderGlassPng(
          program,
          GlassExportScene(
            material: GlassMaterial(blur: 32, refraction: 24, thickness: 40),
            shape: GlassShape.text,
            text: 'MMMMMMMMMMMMMMMMMMMMMMMM',
            position: const ui.Offset(20, -65),
            movement: 1.7,
          ),
          size: size,
        );
        final image = await decode(png);
        try {
          expect(image.width, size.width);
          expect(image.height, size.height);
          final data = (await image.toByteData())!.buffer.asUint8List();
          expect(data[(100 * size.width + 100) * 4 + 3], 255);
          expect(
            data.where((v) => v != 0).length,
            greaterThan(data.length ~/ 2),
          );
        } finally {
          image.dispose();
        }
        expect(viewport.backdrop.sharp, same(sharp));
        expect(viewport.backdrop.generations, generations);
        expect(viewport.backdrop.bounds, bounds);
        expect(viewport.backdrop.bytes, bytes);
        expect(viewport.surfaceGenerations, 1);
      },
    );
    test(
      'PNG ${size.label}: transparent counters, moved vector, antialias',
      () async {
        final scene = GlassExportScene(
          material: GlassMaterial(
            blur: 0,
            refraction: 0,
            reflection: 0,
            tint: const ArgbColor(0xffffffff),
          ),
          shape: GlassShape.text,
          text: 'A',
          background: GlassBackground.transparent,
          position: const ui.Offset(35, 40),
        );
        final image = await decode(
          await renderGlassPng(program, scene, size: size),
        );
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          ))!.buffer.asUint8List();
          final renderer = GlassLabRenderer(program);
          try {
            final path = renderer.textPath('A');
            final ratio = size.width / 960;
            var inside = 0, holes = 0, partial = 0;
            final bounds = path.getBounds().shift(scene.position);
            for (
              var y = (bounds.top * ratio).ceil() + 3;
              y < (bounds.bottom * ratio).floor() - 3;
              y++
            ) {
              for (
                var x = (bounds.left * ratio).ceil() + 3;
                x < (bounds.right * ratio).floor() - 3;
                x++
              ) {
                final local =
                    ui.Offset((x + .5) / ratio, (y + .5) / ratio) -
                    scene.position;
                final alpha = data[(y * size.width + x) * 4 + 3];
                if (path.contains(local) && alpha == 255) inside++;
                if (!path.contains(local) && alpha == 0) holes++;
                if (alpha > 0 && alpha < 255) partial++;
              }
            }
            expect(inside, greaterThan(1000));
            expect(holes, greaterThan(1000));
            expect(partial, greaterThan(100));
            expect(data[3], 0);
          } finally {
            renderer.dispose();
          }
        } finally {
          image.dispose();
        }
      },
    );
  }
  test('export failure leaves the following export usable', () async {
    await expectLater(
      renderGlassPng(
        program,
        const GlassExportScene(
          material: GlassMaterial.regular,
          shape: GlassShape.text,
          text: ' ',
        ),
      ),
      throwsArgumentError,
    );
    final image = await decode(
      await renderGlassPng(
        program,
        const GlassExportScene(material: GlassMaterial.clear),
      ),
    );
    image.dispose();
  });
  test(
    'writes actual high quality diagonal and glyph PNG references',
    () async {
      final folder = Directory('build/shadow-evidence/glass-quality-visual');
      await folder.create(recursive: true);
      for (final text in ['A', 'GLASS', 'OBO']) {
        for (final size in GlassPngSize.values) {
          final png = await renderGlassPng(
            program,
            GlassExportScene(
              material: GlassMaterial.regular,
              shape: GlassShape.text,
              text: text,
            ),
            size: size,
          );
          await File('${folder.path}/$text-${size.width}.png')
              .writeAsBytes(png);
        }
      }
    },
  );
}
