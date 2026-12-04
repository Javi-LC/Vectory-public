import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/effects_lab_app.dart';
import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_renderer.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';

void main() {
  test('wall intent validates boundaries, equality and dormant settings', () {
    expect(ShadowWallProjection(), ShadowWallProjection.defaults);
    expect(ShadowWallProjection(separation: 0, angle: -75).separation, 0);
    expect(ShadowWallProjection(separation: 64, angle: 75).angle, 75);
    for (final value in [-.1, 64.1, double.nan, double.infinity]) {
      expect(
        () => ShadowWallProjection(separation: value),
        throwsArgumentError,
      );
    }
    for (final value in [-75.1, 75.1, double.nan, double.negativeInfinity]) {
      expect(() => ShadowWallProjection(angle: value), throwsArgumentError);
    }
    final initial = OuterShadow(
      projection: ShadowProjection(length: 120, angle: 15, elevation: 3),
      offset: const Vec2(7, 18),
      spread: 5,
    );
    final wall = initial.copyWith(
      kind: ShadowKind.wall,
      wall: ShadowWallProjection(separation: 20, angle: -25),
    );
    expect(wall.copyWith(), wall);
    expect(wall.copyWith().hashCode, wall.hashCode);
    expect(wall, isNot(initial));
    expect(wall.copyWith(wall: ShadowWallProjection()), isNot(wall));
    expect(
      wall.copyWith(kind: ShadowKind.studio).projection,
      initial.projection,
    );
    expect(wall.copyWith(kind: ShadowKind.traditional).offset, initial.offset);
    expect(wall.copyWith(kind: ShadowKind.traditional).spread, initial.spread);
    expect(() => wall.wall.copyWith(separation: 65), throwsArgumentError);
  });

  test('wall edits roundtrip, cancel and undo as one session', () {
    final controller = EffectsLabController(),
        restored = EffectsLabController();
    addTearDown(controller.dispose);
    addTearDown(restored.dispose);
    final original = controller.shadows('wall-text').first;
    controller.edit('wall-text', 0);
    controller.preview(
      original.copyWith(wall: ShadowWallProjection(separation: 0)),
    );
    controller.cancel();
    expect(controller.shadows('wall-text').first, original);
    expect(controller.canUndo, isFalse);
    controller.edit('wall-text', 0);
    controller.preview(original.copyWith(blur: 40));
    final changed = controller
        .shadows('wall-text')
        .first
        .copyWith(
          wall: ShadowWallProjection(separation: 22, angle: -18),
          textTarget: TextBorderTarget.frame,
          gradient: FillGradient(
            kind: GradientKind.linear,
            stops: const [
              GradientStop(0, ArgbColor(0x80010203)),
              GradientStop(1, ArgbColor(0x10010203)),
            ],
          ),
        );
    controller.preview(changed);
    final encoded = controller.encode();
    expect((jsonDecode(encoded) as Map)['effectsLabVersion'], 3);
    restored.decode(encoded, labNodeIds);
    expect(restored.encode(), encoded);
    expect(restored.shadows('wall-text').first, changed);
    controller.undo();
    expect(controller.shadows('wall-text').first, original);
    controller.redo();
    expect(controller.shadows('wall-text').first, changed);
  });

  test(
    'v2 floor settings migrate with default wall intent and reject wall type',
    () {
      final controller = EffectsLabController();
      addTearDown(controller.dispose);
      final root = jsonDecode(controller.encode()) as Map;
      final studio = Map<String, Object?>.from(
        root['shadows']['studio-card'][0] as Map,
      )..remove('wall');
      final legacy = {
        'effectsLabVersion': 2,
        'shadows': {
          'studio-card': [studio],
        },
      };
      controller.decode(jsonEncode(legacy), labNodeIds);
      expect(controller.shadows('studio-card').first.kind, ShadowKind.studio);
      expect(
        controller.shadows('studio-card').first.wall,
        ShadowWallProjection.defaults,
      );
      final encoded = controller.encode();
      studio['kind'] = 'wall';
      expect(
        () => controller.decode(jsonEncode(legacy), labNodeIds),
        throwsFormatException,
      );
      expect(controller.encode(), encoded);
      studio['kind'] = 'studio';
      studio['wall'] = {'separation': 12, 'angle': 0};
      expect(
        () => controller.decode(jsonEncode(legacy), labNodeIds),
        throwsFormatException,
      );
      expect(controller.encode(), encoded);
    },
  );

  test('invalid wall imports preserve live preview, session and history', () {
    final controller = EffectsLabController();
    addTearDown(controller.dispose);
    final encoded = controller.encode();
    final original = controller.shadows('wall-card').first;
    controller.edit('wall-card', 0);
    controller.preview(original.copyWith(blur: 19));
    final preview = controller.shadows('wall-card');
    final edits = <void Function(Map)>[
      (root) => root['shadows']['wall-card'][0].remove('wall'),
      (root) => root['shadows']['wall-card'][0]['wall'] = null,
      (root) => root['shadows']['wall-card'][0]['wall'].remove('angle'),
      (root) => root['shadows']['wall-card'][0]['wall']['separation'] = -1,
      (root) => root['shadows']['wall-card'][0]['wall']['separation'] = 65,
      (root) => root['shadows']['wall-card'][0]['wall']['separation'] = '12',
      (root) => root['shadows']['wall-card'][0]['wall']['angle'] = 76,
      (root) => root['shadows']['wall-card'][0]['wall']['unexpected'] = true,
    ];
    for (final edit in edits) {
      final invalid = jsonDecode(encoded) as Map;
      edit(invalid);
      expect(
        () => controller.decode(jsonEncode(invalid), labNodeIds),
        throwsFormatException,
      );
      expect(controller.shadows('wall-card'), preview);
      expect(controller.editingNode, 'wall-card');
      expect(controller.editingIndex, 0);
    }
    controller.cancel();
    expect(controller.shadows('wall-card').first, original);
    expect(controller.canUndo, isFalse);
  });

  for (final size in [
    const Size(1440, 960),
    const Size(390, 844),
    const Size(320, 400),
  ]) {
    testWidgets(
      'wall controls retain floor and traditional settings at $size',
      (tester) async {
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
        expect(
          tester
              .widget<DropdownButton<LabBackground>>(
                find.byKey(const Key('lab-background')),
              )
              .value,
          LabBackground.white,
        );
        final original = controller.shadows('wall-card').first;
        await _tap(tester, 'lab-shadow-0');
        expect(find.byKey(const Key('shadow-x')), findsNothing);
        expect(find.byKey(const Key('shadow-length')), findsNothing);
        expect(find.byKey(const Key('shadow-spread')), findsNothing);
        await _field(tester, 'shadow-separation', '22');
        await _field(tester, 'shadow-wall-angle', '-20');
        await _field(tester, 'shadow-blur', '40');
        final edited = controller.shadows('wall-card').first;
        expect(edited.wall, ShadowWallProjection(separation: 22, angle: -20));
        expect(edited.blur, 40);
        expect(
          tester
              .widget<EditorValueField>(
                find.byKey(const Key('shadow-wall-angle')),
              )
              .suffix,
          '°',
        );
        await _field(tester, 'shadow-separation', '65');
        expect(controller.shadows('wall-card').first.wall.separation, 22);
        await _tap(tester, 'shadow-kind-studio');
        await _field(tester, 'shadow-length', '160');
        await _tap(tester, 'shadow-kind-traditional');
        await _field(tester, 'shadow-x', '9');
        await _tap(tester, 'shadow-kind-wall');
        final returned = controller.shadows('wall-card').first;
        expect(returned.wall, edited.wall);
        expect(returned.projection.length, 160);
        expect(returned.offset.x, 9);
        await _tap(tester, 'shadow-preset-Pared');
        expect(
          controller.shadows('wall-card').first.wall,
          ShadowWallProjection.defaults,
        );
        expect(controller.shadows('wall-card').first.blur, 24);
        expect(
          controller.shadows('wall-card').first.color,
          const ArgbColor(0x48000000),
        );
        await _tap(tester, 'shadow-close');
        controller.undo();
        await tester.pumpAndSettle();
        expect(controller.shadows('wall-card').first, original);
        controller.redo();
        await tester.pumpAndSettle();
        expect(controller.shadows('wall-card').first.kind, ShadowKind.wall);
        expect(controller.shadows('wall-card').first.projection.length, 160);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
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
