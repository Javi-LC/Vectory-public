import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets('gradient modes, stops and reopen work at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      final before = controller.document;
      await tester.pumpWidget(VectoryApp(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          Key('${size.width >= 900 ? 'desktop' : 'mobile'}-tool-style'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('inspector-color-picker-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('canvas-clip')), findsOneWidget);
      await tester.tap(find.byKey(const Key('color-mode-linear')));
      await tester.pumpAndSettle();
      final dial = find.byKey(const Key('gradient-angle-dial'));
      await tester.ensureVisible(dial);
      final dialRect = tester.getRect(dial);
      await tester.tapAt(dialRect.center + const Offset(0, 20));
      await tester.pumpAndSettle();
      expect(
        gradientOf(controller.selectedNode!)!.angle,
        closeTo(1.570796, .001),
      );
      await tester.enterText(find.byKey(const Key('gradient-angle')), '45');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        gradientOf(controller.selectedNode!)!.angle,
        closeTo(.785398, .001),
      );
      for (final preset in const [
        ('horizontal', 0.0),
        ('vertical', 90.0),
        ('diagonal-1', 45.0),
        ('diagonal-2', 135.0),
      ]) {
        final button = find.byKey(Key('gradient-preset-${preset.$1}'));
        await tester.ensureVisible(button);
        // Pending numeric input must be committed before the chosen preset.
        await tester.enterText(find.byKey(const Key('gradient-angle')), '10');
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(
          gradientOf(controller.selectedNode!)!.angle,
          closeTo(preset.$2 * 3.141592653589793 / 180, .001),
        );
        expect(controller.document.revision, before.revision);
      }
      await tester.ensureVisible(find.byKey(const Key('color-picker-apply')));
      await tester.tap(find.byKey(const Key('color-mode-radial')));
      await tester.pumpAndSettle();
      for (final key in [
        'gradient-center-x',
        'gradient-center-y',
        'gradient-radius',
      ]) {
        final slider = find.byKey(Key('$key-slider'));
        await tester.ensureVisible(slider);
        final rect = tester.getRect(slider);
        await tester.tapAt(rect.center + Offset(rect.width * .2, 0));
        await tester.pumpAndSettle();
      }
      var radial = gradientOf(controller.selectedNode!)!;
      expect(radial.center.x, greaterThan(.5));
      expect(radial.center.y, greaterThan(.5));
      expect(radial.radius, greaterThan(.5));
      final previousRadius = radial.radius;
      final radiusSlider = find.byKey(const Key('gradient-radius-slider'));
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(radiusSlider),
          scrollDelta: const Offset(0, -20),
        ),
      );
      await tester.pumpAndSettle();
      radial = gradientOf(controller.selectedNode!)!;
      expect(radial.radius, closeTo(previousRadius + .01, .001));
      expect(controller.document.revision, before.revision);
      await tester.ensureVisible(find.byKey(const Key('color-mode-linear')));
      for (final kind in GradientKind.values) {
        await tester.tap(find.byKey(Key('color-mode-${kind.name}')));
        await tester.pumpAndSettle();
        expect(gradientOf(controller.selectedNode!)!.kind, kind);
        expect(controller.document.revision, before.revision);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byKey(const Key('gradient-add')));
      await tester.pumpAndSettle();
      expect(gradientOf(controller.selectedNode!)!.stops.length, 3);
      await tester.enterText(find.byKey(const Key('gradient-position')), '35');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(gradientOf(controller.selectedNode!)!.stops[1].position, .35);
      // Pending stop color is committed before switching types.
      await tester.ensureVisible(find.byKey(const Key('color-value-hex')));
      await tester.enterText(
        find.byKey(const Key('color-value-hex')),
        '80FF0000',
      );
      await tester.ensureVisible(find.byKey(const Key('color-mode-linear')));
      await tester.tap(find.byKey(const Key('color-mode-linear')));
      await tester.pumpAndSettle();
      expect(
        gradientOf(controller.selectedNode!)!.stops[1].color,
        const ArgbColor(0x80ff0000),
      );
      await tester.ensureVisible(find.byKey(const Key('color-picker-apply')));
      await tester.tap(find.byKey(const Key('color-picker-apply')));
      await tester.pumpAndSettle();
      expect(controller.document.revision, before.revision + 1);
      final fill = gradientOf(controller.selectedNode!);
      await tester.tap(find.byKey(const Key('inspector-color-picker-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('gradient-preview')), findsOneWidget);
      await tester.tap(find.byKey(const Key('color-mode-solid')));
      await tester.pumpAndSettle();
      expect(gradientOf(controller.selectedNode!), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(gradientOf(controller.selectedNode!), fill);
      controller.undo();
      expect(controller.selectedNode, before.nodeById('shape-1'));
      controller.redo();
      expect(gradientOf(controller.selectedNode!), fill);
      expect(tester.takeException(), isNull);
    });
  }
}
