import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';

import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_renderer.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';

void main() {
  test('shadow intent validates limits and fill equality', () {
    expect(() => OuterShadow(blur: double.nan), throwsArgumentError);
    expect(() => OuterShadow(offset: const Vec2(201, 0)), throwsArgumentError);
    expect(() => OuterShadow(spread: -65), throwsArgumentError);
    final gradient = FillGradient(
      kind: GradientKind.radial,
      stops: const [
        GradientStop(0, ArgbColor(0xffff0000)),
        GradientStop(1, ArgbColor(0xff0000ff)),
      ],
    );
    final shadow = OuterShadow(gradient: gradient);
    expect(shadow.copyWith(), shadow);
    expect(shadow.copyWith(clearGradient: true).gradient, isNull);
  });
  test('preview, cancellation, commit and redo preserve stack', () {
    final c = EffectsLabController();
    addTearDown(c.dispose);
    final original = c.shadows('text');
    c.edit('text', 0);
    c.preview(original.first.copyWith(blur: 32));
    c.preview(c.shadows('text').first.copyWith(spread: 4));
    c.commit();
    final changed = c.shadows('text');
    c.undo();
    expect(c.shadows('text'), original);
    c.edit('text', 0);
    c.preview(OuterShadow(blur: 80));
    c.cancel();
    expect(c.shadows('text'), original);
    c.redo();
    expect(c.shadows('text'), changed);
    c.add('text');
    c.preview(OuterShadow(offset: const Vec2(8, 9)));
    c.commit();
    final stack = c.shadows('text');
    c.remove('text', 0);
    expect(c.shadows('text'), [stack.last]);
    c.undo();
    expect(c.shadows('text'), stack);
    expect(() => c.shadows('text').add(OuterShadow()), throwsUnsupportedError);
  });
  test('Lab settings roundtrip and invalid imports are atomic', () {
    final c = EffectsLabController(), d = EffectsLabController();
    addTearDown(c.dispose);
    addTearDown(d.dispose);
    final g = FillGradient(
      kind: GradientKind.angular,
      angle: 45,
      stops: const [
        GradientStop(0, ArgbColor(0xffff0000)),
        GradientStop(1, ArgbColor(0xff00ffff)),
      ],
    );
    c.edit('text', 0);
    c.preview(
      OuterShadow(
        gradient: g,
        blur: 0,
        spread: -4,
        textTarget: TextBorderTarget.frame,
        enabled: false,
      ),
    );
    c.add('text');
    c.commit();
    final encoded = c.encode();
    d.decode(encoded, labNodeIds);
    expect(d.encode(), encoded);
    final broken = jsonDecode(encoded) as Map;
    broken['shadows']['text'][0]['blur'] = -1;
    expect(
      () => d.decode(jsonEncode(broken), labNodeIds),
      throwsFormatException,
    );
    expect(d.encode(), encoded);
    broken['effectsLabVersion'] = 99;
    expect(
      () => d.decode(jsonEncode(broken), labNodeIds),
      throwsFormatException,
    );
    d.undo();
    expect(d.shadows('text').length, 1);
  });
  test('hard shadow, expansion and contraction have exact coverage', () async {
    final source = Path()..addRect(const Rect.fromLTWH(30, 30, 40, 40));
    for (final spread in [0.0, 10.0, -10.0]) {
      final drawing = OuterShadowDrawing.compile(
        source,
        const Rect.fromLTWH(30, 30, 40, 40),
        OuterShadow(
          color: const ArgbColor(0xffff0000),
          blur: 0,
          offset: const Vec2(10, 0),
          spread: spread,
        ),
      );
      final pixels = await _pixels((canvas) => drawing.draw(canvas), size: 120);
      int alpha(int x, int y) => pixels[(y * 120 + x) * 4 + 3];
      expect(alpha(55, 50), 255);
      expect(alpha((40 - spread - 2).toInt(), 50), 0);
      expect(alpha((40 - spread + 2).toInt(), 50), 255);
      expect(alpha((80 + spread + 2).toInt(), 50), 0);
    }
  });
  test('glyph silhouette retains counters and frame differs', () {
    final node = TextNode(
      id: 't',
      name: '',
      position: const Vec2(20, 20),
      size: const Size2(100, 80),
      text: 'O',
      fontSize: 80,
      color: const ArgbColor(0xffffffff),
    );
    final glyph = nodeEffectOutline(node, TextBorderTarget.glyphs),
        frame = nodeEffectOutline(node, TextBorderTarget.frame);
    expect(glyph.contains(const Offset(55, 55)), isFalse);
    expect(frame.contains(const Offset(55, 55)), isTrue);
    expect(glyph.getBounds().width, lessThan(frame.getBounds().width));
  });
  test(
    'retained and reference drawing agree, disabled comparison and cache bound',
    () async {
      final c = EffectsLabController();
      addTearDown(c.dispose);
      final renderer = EffectsSceneRenderer();
      final nodes = labScenes[LabScene.combined]!;
      c.edit('combined-text', 0);
      c.preview(
        OuterShadow(blur: 0, spread: 3, color: const ArgbColor(0x80ff0000)),
      );
      c.commit();
      final cached = await _pixels(
        (canvas) => renderer.paint(
          canvas,
          nodes,
          c,
          LabBackground.transparent,
          checker: false,
        ),
        size: 960,
        height: 640,
      );
      final reference = await _pixels(
        (canvas) => renderer.paint(
          canvas,
          nodes,
          c,
          LabBackground.transparent,
          checker: false,
          retained: false,
        ),
        size: 960,
        height: 640,
      );
      expect(cached, reference);
      final none = await _pixels(
        (canvas) => renderer.paint(
          canvas,
          nodes,
          c,
          LabBackground.transparent,
          checker: false,
          showEffects: false,
        ),
        size: 960,
        height: 640,
      );
      expect(cached, isNot(equals(none)));
      for (var i = 0; i < 150; i++) {
        c.edit('combined-text', 0);
        c.preview(OuterShadow(blur: 0, offset: Vec2(i.toDouble(), 0)));
        c.commit();
        final recorder = ui.PictureRecorder();
        renderer.paint(Canvas(recorder), nodes, c, LabBackground.light);
        recorder.endRecording().dispose();
      }
      expect(renderer.entries, lessThanOrEqualTo(128));
      expect(renderer.hits, greaterThan(0));
    },
  );
}

Future<List<int>> _pixels(
  void Function(Canvas) paint, {
  required int size,
  int? height,
}) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(size, height ?? size);
    try {
      return (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!.buffer.asUint8List().toList();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}
