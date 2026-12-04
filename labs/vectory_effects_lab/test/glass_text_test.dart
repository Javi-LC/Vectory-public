import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/glass_lab_controller.dart';
import 'package:vectory_effects_lab/glass_lab_renderer.dart';

Future<ui.FragmentProgram> program() =>
    ui.FragmentProgram.fromAsset('packages/vectory/shaders/liquid_glass.frag');
Future<Uint8List> render(void Function(Canvas) paint) async {
  final r = ui.PictureRecorder();
  paint(Canvas(r));
  final p = r.endRecording();
  try {
    final image = await p.toImage(960, 640);
    try {
      return (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    p.dispose();
  }
}

int pixel(Uint8List data, int x, int y, int c) => data[(y * 960 + x) * 4 + c];
void main() {
  test(
    'text and position have one reversible operation and cancel keeps redo',
    () {
      final c = GlassLabController();
      addTearDown(c.dispose);
      c.startMove();
      c.previewMove(const Vec2(10, 12));
      c.previewMove(const Vec2(70, 80));
      c.commit();
      expect(c.position, const Vec2(70, 80));
      c.undo();
      expect(c.position, const Vec2(0, 0));
      expect(c.canUndo, isFalse);
      c.startMove();
      c.previewMove(const Vec2(100, 120));
      c.cancel();
      expect(c.position, const Vec2(0, 0));
      expect(c.canRedo, isTrue);
      c.redo();
      expect(c.position, const Vec2(70, 80));
      expect(c.changeText('OBO'), isTrue);
      expect(c.text, 'OBO');
      c.undo();
      expect(c.text, 'GLASS');
      expect(c.position, const Vec2(70, 80));
      c.redo();
      expect(c.text, 'OBO');
      for (final invalid in [
        '',
        ' ',
        'two\nlines',
        'abcdefghijklmnopqrstuvwxy',
      ]) {
        expect(c.changeText(invalid), isFalse);
        expect(c.text, 'OBO');
      }
      c.startMove();
      expect(
        () => c.previewMove(const Vec2(double.nan, 0)),
        throwsFormatException,
      );
      c.cancel();
    },
  );
  test('settings v2 roundtrip text position and v1 keeps object values', () {
    final c = GlassLabController(), d = GlassLabController();
    addTearDown(c.dispose);
    addTearDown(d.dispose);
    c.changeText('ÁRBOL');
    c.startMove();
    c.previewMove(const Vec2(32, -18));
    c.commit();
    d.decode(c.encode());
    expect(d.text, 'ÁRBOL');
    expect(d.position, const Vec2(32, -18));
    d.undo();
    expect(d.text, 'GLASS');
    expect(d.position, const Vec2(0, 0));
    d.redo();
    final legacy = jsonDecode(c.encode()) as Map<String, dynamic>;
    legacy.remove('text');
    legacy.remove('position');
    legacy['glassLabVersion'] = 1;
    legacy['blur'] = 20;
    d.decode(jsonEncode(legacy));
    expect(d.text, 'ÁRBOL');
    expect(d.position, const Vec2(32, -18));
    expect(d.material.blur, 20);
    d.edit();
    d.preview(GlassMaterial.clear);
    for (final edit in [
      {'text': 'bad\ntext'},
      {
        'position': {'x': 3000, 'y': 0},
      },
      {
        'position': {'x': 1},
      },
      {'text': 3},
    ]) {
      final decoded = jsonDecode(c.encode()) as Map<String, dynamic>;
      expect(
        () => d.decode(jsonEncode({...decoded, ...edit})),
        throwsA(anything),
      );
      expect(d.editing, isTrue);
      expect(d.material, GlassMaterial.clear);
    }
  });
  test(
    'glyph glass preserves holes and samples the newly occupied backdrop',
    () async {
      final renderer = GlassLabRenderer(await program());
      addTearDown(renderer.dispose);
      final surface = renderer.surface('OBO');
      final plain = GlassMaterial(
        blur: 0,
        refraction: 0,
        reflection: 0,
        tint: const ArgbColor(0),
      );
      // With neutral material, both letters and their holes must equal the prefix.
      final prefix = await render(
        (c) => renderer.paint(c, material: plain, enabled: false),
      );
      final neutral = await render(
        (c) => renderer.paint(
          c,
          material: plain,
          shape: GlassShape.text,
          text: 'OBO',
          strict: true,
        ),
      );
      for (var y = 250; y < 390; y += 11) {
        for (var x = 200; x < 760; x += 13) {
          for (var channel = 0; channel < 4; channel++) {
            expect(
              pixel(neutral, x, y, channel),
              closeTo(pixel(prefix, x, y, channel), 2),
            );
          }
        }
      }
      final tint = plain.copyWith(tint: const ArgbColor(0x88ffffff));
      final moved = await render(
        (c) => renderer.paint(
          c,
          material: tint,
          shape: GlassShape.text,
          text: 'OBO',
          position: const Offset(80, 60),
          strict: true,
        ),
      );
      var filled = 0, empty = 0;
      final bounds = surface.path.getBounds();
      for (
        var y = bounds.top.ceil() + 3;
        y < bounds.bottom.floor() - 3;
        y += 9
      ) {
        for (
          var x = bounds.left.ceil() + 3;
          x < bounds.right.floor() - 3;
          x += 9
        ) {
          final point = Offset(x + .5, y + .5);
          final inside = surface.path.contains(point);
          if (inside &&
              surface.path.contains(point + const Offset(1, 1)) &&
              surface.path.contains(point - const Offset(1, 1))) {
            expect(
              pixel(moved, x + 80, y + 60, 0),
              greaterThanOrEqualTo(pixel(prefix, x + 80, y + 60, 0)),
            );
            filled++;
          } else if (!inside &&
              !surface.path.contains(point + const Offset(2, 2)) &&
              !surface.path.contains(point - const Offset(2, 2))) {
            for (var channel = 0; channel < 4; channel++) {
              expect(
                pixel(moved, x + 80, y + 60, channel),
                pixel(prefix, x + 80, y + 60, channel),
              );
            }
            empty++;
          }
        }
      }
      expect(filled, greaterThan(100));
      expect(empty, greaterThan(100));
      expect(
        renderer.surfaceGenerations,
        1,
        reason: 'Moving must not rebuild glyph geometry.',
      );
    },
  );
  test(
    'glyph bevel has visible lensing and transparent export has empty counters',
    () async {
      final drawing = GlassMaterialDrawing(await program());
      addTearDown(drawing.dispose);
      final cache = GlassBackdrop();
      addTearDown(cache.dispose);
      final ring = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(const Rect.fromLTWH(240, 160, 300, 300))
        ..addOval(const Rect.fromLTWH(300, 220, 180, 180));
      final surface = GlassPathSurface(ring);
      addTearDown(surface.dispose);
      final r = ui.PictureRecorder();
      final c = Canvas(r);
      for (var x = 0; x < 960; x += 8) {
        c.drawRect(
          Rect.fromLTWH(x.toDouble(), 0, 8, 640),
          Paint()..color = Color(x % 16 == 0 ? 0x80ff0000 : 0x800000ff),
        );
      }
      final prefix = r.endRecording();
      addTearDown(prefix.dispose);
      final neutral = GlassMaterial(
        blur: 0,
        refraction: 0,
        reflection: 0,
        tint: const ArgbColor(0),
      );
      Future<Uint8List> paint(GlassMaterial m) {
        cache.prepare(
          prefix,
          0,
          RRect.fromRectAndRadius(ring.getBounds(), Radius.zero),
          m,
          1,
          reservedBytes: surface.bytes,
        );
        return render((c) {
          c.drawPicture(prefix);
          drawing.drawPath(c, surface, m, cache);
        });
      }

      final sharp = await paint(neutral),
          lens = await paint(neutral.copyWith(refraction: 12));
      var changed = 0;
      for (var y = 180; y < 440; y += 2) {
        for (var x = 250; x < 530; x += 2) {
          if ((pixel(sharp, x, y, 0) - pixel(lens, x, y, 0)).abs() > 30) {
            changed++;
          }
        }
      }
      expect(changed, greaterThan(300));
      expect(pixel(lens, 390, 310, 3), 128);
      expect(pixel(lens, 390, 310, 0), pixel(sharp, 390, 310, 0));
      final transparent = await render(
        (c) => drawing.drawPath(
          c,
          surface,
          neutral.copyWith(tint: const ArgbColor(0x80ffffff)),
          cache,
        ),
      );
      expect(pixel(transparent, 390, 310, 3), 0);
      expect(pixel(transparent, 20, 20, 3), 0);
    },
  );
  test('writes actual glass glyph gallery and retains mask across movement', () async {
    final renderer = GlassLabRenderer(await program());
    addTearDown(renderer.dispose);
    final folder = Directory(
      'build/shadow-evidence/glass-text-visual-${DateTime.now().millisecondsSinceEpoch}',
    );
    await folder.create(recursive: true);
    for (final (name, text, material, bg, pos) in [
      (
        'glass-letters-regular',
        'GLASS',
        GlassMaterial.regular,
        GlassBackground.colors,
        Offset.zero,
      ),
      (
        'glass-letters-clear',
        'GLASS',
        GlassMaterial.clear,
        GlassBackground.colors,
        const Offset(80, 70),
      ),
      (
        'glass-letters-holes',
        'OBO',
        GlassMaterial.clear,
        GlassBackground.dark,
        Offset.zero,
      ),
    ]) {
      final r = ui.PictureRecorder();
      renderer.paint(
        Canvas(r),
        material: material,
        shape: GlassShape.text,
        text: text,
        background: bg,
        position: pos,
        strict: true,
      );
      final p = r.endRecording();
      final image = await p.toImage(960, 640);
      try {
        final b = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File('${folder.path}/$name.png')
            .writeAsBytes(b.buffer.asUint8List());
      } finally {
        image.dispose();
        p.dispose();
      }
    }
    final generations = renderer.surfaceGenerations;
    for (var i = 0; i < 60; i++) {
      final r = ui.PictureRecorder();
      renderer.paint(
        Canvas(r),
        material: GlassMaterial.clear,
        shape: GlassShape.text,
        text: 'OBO',
        background: GlassBackground.dark,
        position: Offset(i * 1.0, 0),
        movement: i * .1,
        strict: true,
      );
      r.endRecording().dispose();
    }
    expect(renderer.surfaceGenerations, generations);
    // ignore: avoid_print
    print('GLASS_TEXT_VISUAL_EVIDENCE=${folder.absolute.path}');
  });
}
