import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/effects_lab_app.dart';
import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';

void main() {
  test('projection validates every finite runtime boundary and remains pure intent', () {
    expect(ShadowProjection(), ShadowProjection.defaults);
    expect(OuterShadow().kind, ShadowKind.traditional);
    expect(ShadowProjection(length: 1, angle: -75, elevation: 0).length, 1);
    expect(
      ShadowProjection(length: 400, angle: 75, elevation: 64).elevation,
      64,
    );
    for (final value in [0.0, 400.1, double.nan, double.infinity]) {
      expect(() => ShadowProjection(length: value), throwsArgumentError);
    }
    for (final value in [-75.1, 75.1, double.nan, double.negativeInfinity]) {
      expect(() => ShadowProjection(angle: value), throwsArgumentError);
    }
    for (final value in [-.1, 64.1, double.nan, double.infinity]) {
      expect(() => ShadowProjection(elevation: value), throwsArgumentError);
    }
    final initial = OuterShadow(offset: const Vec2(12, 18), spread: 4);
    final studio = initial.copyWith(
      kind: ShadowKind.studio,
      projection: ShadowProjection(length: 160, angle: -25, elevation: 6),
    );
    expect(studio.copyWith(), studio);
    expect(studio.copyWith().hashCode, studio.hashCode);
    expect(
      studio.copyWith(kind: ShadowKind.traditional).offset,
      initial.offset,
    );
    expect(
      studio.copyWith(kind: ShadowKind.traditional).spread,
      initial.spread,
    );
    expect(studio, isNot(initial));
    expect(studio.copyWith(projection: ShadowProjection()), isNot(studio));
    expect(() => studio.projection.copyWith(length: 0), throwsArgumentError);
  });

  test('studio edits roundtrip with color, text intent and one undo step', () {
    final controller = EffectsLabController(),
        restored = EffectsLabController();
    addTearDown(controller.dispose);
    addTearDown(restored.dispose);
    final original = controller.shadows('studio-text').first;
    final gradient = FillGradient(
      kind: GradientKind.radial,
      stops: const [
        GradientStop(0, ArgbColor(0xa0201030)),
        GradientStop(1, ArgbColor(0x10201030)),
      ],
    );
    controller.edit('studio-text', 0);
    controller.preview(
      original.copyWith(blur: 44, textTarget: TextBorderTarget.frame),
    );
    final changed = controller
        .shadows('studio-text')
        .first
        .copyWith(
          color: const ArgbColor(0x80010203),
          gradient: gradient,
          projection: ShadowProjection(length: 140, angle: 25, elevation: 10),
          enabled: false,
        );
    controller.preview(changed);
    final encoded = controller.encode();
    expect((jsonDecode(encoded) as Map)['effectsLabVersion'], 3);
    restored.decode(encoded, labNodeIds);
    expect(restored.encode(), encoded);
    controller.undo();
    expect(controller.shadows('studio-text').first, original);
    controller.redo();
    expect(controller.shadows('studio-text').first, changed);
  });

  test('legacy Lab v1 always migrates to traditional shadows', () {
    final controller = EffectsLabController();
    addTearDown(controller.dispose);
    final legacy = jsonDecode(controller.encode()) as Map;
    legacy['effectsLabVersion'] = 1;
    for (final list in (legacy['shadows'] as Map).values) {
      for (final shadow in list as List) {
        (shadow as Map).remove('kind');
        shadow.remove('projection');
        shadow.remove('wall');
      }
    }
    controller.decode(jsonEncode(legacy), labNodeIds);
    for (final id in labNodeIds) {
      for (final shadow in controller.shadows(id)) {
        expect(shadow.kind, ShadowKind.traditional);
        expect(shadow.projection, ShadowProjection.defaults);
      }
    }
    expect((jsonDecode(controller.encode()) as Map)['effectsLabVersion'], 3);
  });

  test(
    'invalid v3 fields, enums and projection leave active preview untouched',
    () {
      final controller = EffectsLabController();
      addTearDown(controller.dispose);
      final encoded = controller.encode();
      final original = controller.shadows('studio-card').first;
      controller.edit('studio-card', 0);
      controller.preview(original.copyWith(blur: 17));
      final preview = controller.shadows('studio-card');
      final edits = <void Function(Map)>[
        (root) => root['effectsLabVersion'] = 4,
        (root) => root['effectsLabVersion'] = 3.0,
        (root) => root['unexpected'] = true,
        (root) => root['shadows']['studio-card'][0]['kind'] = 'unknown',
        (root) => root['shadows']['studio-card'][0].remove('kind'),
        (root) => root['shadows']['studio-card'][0]['unexpected'] = 0,
        (root) => root['shadows']['studio-card'][0]['projection'] = null,
        (root) =>
            root['shadows']['studio-card'][0]['projection'].remove('angle'),
        (root) => root['shadows']['studio-card'][0]['projection']['length'] = 0,
        (root) => root['shadows']['studio-card'][0]['projection']['angle'] = 76,
        (root) =>
            root['shadows']['studio-card'][0]['projection']['elevation'] = 65,
        (root) =>
            root['shadows']['studio-card'][0]['projection']['angle'] = '0',
        (root) => root['shadows']['studio-card'][0]['projection']['extra'] = 1,
        (root) => root['shadows']['studio-card'][0]['target'] = 'unknown',
      ];
      for (final edit in edits) {
        final invalid = jsonDecode(encoded) as Map;
        edit(invalid);
        expect(
          () => controller.decode(jsonEncode(invalid), labNodeIds),
          throwsFormatException,
        );
        expect(controller.shadows('studio-card'), preview);
        expect(controller.editingNode, 'studio-card');
        expect(controller.editingIndex, 0);
      }
      controller.cancel();
      expect(controller.shadows('studio-card').first, original);
      expect(controller.canUndo, isFalse);
    },
  );

  for (final size in [
    const Size(1440, 960),
    const Size(390, 844),
    const Size(320, 400),
  ]) {
    testWidgets('studio controls, units, switching and cancel at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = EffectsLabController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(EffectsLabApp(controller: controller));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DropdownButton<LabScene>>(
              find.byKey(const Key('lab-scene')),
            )
            .value,
        LabScene.wallReference,
      );
      tester
          .widget<DropdownButton<LabScene>>(find.byKey(const Key('lab-scene')))
          .onChanged!(LabScene.studio);
      await tester.pumpAndSettle();
      final original = controller.shadows('studio-card').first;
      await _tap(tester, 'lab-shadow-0');
      expect(find.byKey(const Key('shadow-x')), findsNothing);
      expect(find.byKey(const Key('shadow-spread')), findsNothing);
      await _field(tester, 'shadow-length', '150');
      await _field(tester, 'shadow-angle', '-20');
      await _field(tester, 'shadow-elevation', '8');
      await _field(tester, 'shadow-blur', '40');
      final edited = controller.shadows('studio-card').first;
      expect(
        edited.projection,
        ShadowProjection(length: 150, angle: -20, elevation: 8),
      );
      expect(edited.blur, 40);
      expect(
        tester
            .widget<EditorValueField>(find.byKey(const Key('shadow-angle')))
            .suffix,
        '°',
      );
      await _field(tester, 'shadow-angle', '76');
      expect(controller.shadows('studio-card').first.projection.angle, -20);
      await _tap(tester, 'shadow-kind-traditional');
      expect(find.byKey(const Key('shadow-length')), findsNothing);
      await _field(tester, 'shadow-x', '22');
      await _field(tester, 'shadow-spread', '5');
      await _tap(tester, 'shadow-kind-studio');
      final returned = controller.shadows('studio-card').first;
      expect(returned.projection, edited.projection);
      expect(returned.offset.x, 22);
      expect(returned.spread, 5);
      expect(returned.color, original.color);
      await _tap(tester, 'shadow-preset-Estudio');
      expect(
        controller.shadows('studio-card').first.projection,
        ShadowProjection.defaults,
      );
      expect(controller.shadows('studio-card').first.blur, 32);
      await _tap(tester, 'shadow-cancel');
      expect(controller.shadows('studio-card').first, original);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _field(WidgetTester tester, String key, String value) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.enterText(finder, value);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}
