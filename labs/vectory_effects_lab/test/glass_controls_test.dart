import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/effects_lab_app.dart';
import 'package:vectory_effects_lab/glass_lab_controller.dart';
import 'package:vectory_effects_lab/glass_lab_export.dart';
import 'package:vectory_effects_lab/glass_lab_screen.dart';
import 'package:vectory_effects_lab/glass_lab_renderer.dart';

void main() {
  for (final size in [
    const Size(1440, 960),
    const Size(390, 844),
    const Size(320, 400),
  ]) {
    testWidgets('glass fields, presets and reversible preview at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = GlassLabController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            extensions: const [EditorPanelColors()],
          ),
          home: GlassLabScreen(controller: c),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('glass-lab-edit')));
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byKey(const Key('glass-refraction')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(field);
      await tester.enterText(field, '18');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(c.material.refraction, 18);
      await tester.enterText(field, '25');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(c.material.refraction, 18);
      await tester.ensureVisible(find.byKey(const Key('glass-preset-Clear')));
      await tester.tap(find.byKey(const Key('glass-preset-Clear')));
      await tester.pumpAndSettle();
      expect(c.material, GlassMaterial.clear);
      await tester.ensureVisible(find.byKey(const Key('glass-cancel')));
      await tester.tap(find.byKey(const Key('glass-cancel')));
      await tester.pumpAndSettle();
      expect(c.material, GlassMaterial.regular);
      expect(c.canUndo, isFalse);
      final png = find.byKey(const Key('glass-lab-png-size'));
      await tester.ensureVisible(png);
      await tester.tap(png);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1920 × 1280').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<DropdownButton<GlassPngSize>>(png).value,
        GlassPngSize.large,
      );
      expect(c.canUndo, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  for (final size in [const Size(1440, 960), const Size(390, 844)]) {
    testWidgets(
      'drag object, edit glass letters, pan outside and undo at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = GlassLabController();
        addTearDown(c.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark().copyWith(
              extensions: const [EditorPanelColors()],
            ),
            home: GlassLabScreen(controller: c),
          ),
        );
        await tester.pumpAndSettle();
        final viewer = tester.widget<InteractiveViewer>(
          find.byType(InteractiveViewer),
        );
        final camera = viewer.transformationController!;
        final before = camera.value.clone();
        final board = find.byKey(const Key('glass-lab-board'));
        Offset point(Offset local) =>
            tester.renderObject<RenderBox>(board).localToGlobal(local);
        final gesture = await tester.startGesture(
          point(const Offset(480, 320)),
          kind: size.width > 850
              ? ui.PointerDeviceKind.mouse
              : ui.PointerDeviceKind.touch,
        );
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(60, 25));
        await tester.pump();
        expect(c.moving, isTrue);
        expect(c.position.x, greaterThan(0));
        final firstMove = c.position.x;
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        expect(
          c.position.x,
          greaterThan(firstMove),
          reason: 'Continue moving after a repaint.',
        );
        await gesture.up();
        await tester.pumpAndSettle();
        expect(c.moving, isFalse);
        expect(
          camera.value,
          before,
          reason: 'Object dragging must not pan the camera.',
        );
        c.undo();
        await tester.pumpAndSettle();
        expect(c.position, const Vec2(0, 0));
        expect(c.canUndo, isFalse);
        final outside = await tester.startGesture(point(const Offset(80, 80)));
        await outside.moveBy(const Offset(30, 0));
        await tester.pump();
        await outside.moveBy(const Offset(35, 20));
        await tester.pump();
        await outside.up();
        await tester.pumpAndSettle();
        expect(c.position, const Vec2(0, 0));
        expect(camera.value, isNot(before));
        camera.value = before;
        await tester.tap(find.byKey(const Key('glass-lab-shape')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Texto').last);
        await tester.pumpAndSettle();
        final text = find.descendant(
          of: find.byKey(const Key('glass-lab-text')),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(text);
        await tester.enterText(text, 'OBO');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(c.text, 'OBO');
        // Choose a filled stem from the retained outline, away from its counters.
        final geometryRenderer = GlassLabRenderer(await programForControls());
        addTearDown(geometryRenderer.dispose);
        final path = geometryRenderer.textPath('OBO');
        Offset? filled;
        final bounds = path.getBounds();
        for (
          var y = bounds.top + 5;
          y < bounds.bottom && filled == null;
          y += 5
        ) {
          for (var x = bounds.left + 5; x < bounds.right; x += 5) {
            if (path.contains(Offset(x, y))) {
              filled = Offset(x, y);
              break;
            }
          }
        }
        expect(filled, isNotNull);
        final textDrag = await tester.startGesture(point(filled!));
        await textDrag.moveBy(const Offset(30, 0));
        await tester.pump();
        await textDrag.moveBy(const Offset(25, 25));
        await tester.pump();
        await textDrag.up();
        await tester.pumpAndSettle();
        expect(c.position.x, greaterThan(0));
        c.undo();
        await tester.pumpAndSettle();
        expect(c.position, const Vec2(0, 0));
        expect(c.text, 'OBO');
        c.undo();
        await tester.pumpAndSettle();
        expect(c.text, 'GLASS');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets('glass mode opens from shadows and returns with session intact', (
    tester,
  ) async {
    await tester.pumpWidget(const EffectsLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lab-glass')));
    await tester.pumpAndSettle();
    expect(find.byType(GlassLabScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('glass-lab-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lab-scene')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<ui.FragmentProgram> programForControls() =>
    ui.FragmentProgram.fromAsset('packages/vectory/shaders/liquid_glass.frag');
