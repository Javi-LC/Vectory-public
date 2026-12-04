import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';

import 'package:vectory_effects_lab/effects_lab_app.dart';
import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';

void main() {
  for (final size in [
    const Size(1440, 960),
    const Size(390, 844),
    const Size(320, 400),
  ]) {
    testWidgets(
      'live effects, shared gradients, undo and text target at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = EffectsLabController();
        addTearDown(c.dispose);
        await tester.pumpWidget(EffectsLabApp(controller: c));
        await tester.pumpAndSettle();
        tester
            .widget<DropdownButton<LabScene>>(
              find.byKey(const Key('lab-scene')),
            )
            .onChanged!(LabScene.text);
        await tester.pumpAndSettle();
        await tap(tester, 'lab-shadow-0');
        await field(tester, 'shadow-blur', '24');
        expect(c.shadows('text').first.blur, 24);
        await tap(tester, 'shadow-target-frame');
        expect(c.shadows('text').first.textTarget, TextBorderTarget.frame);
        await tap(tester, 'shadow-color');
        await tap(tester, 'color-mode-linear');
        expect(c.shadows('text').first.gradient?.kind, GradientKind.linear);
        expect(find.byKey(const Key('saved-library-view')), findsOneWidget);
        await tap(tester, 'color-picker-apply');
        await tap(tester, 'shadow-close');
        await tap(tester, 'lab-add');
        expect(c.shadows('text').length, 2);
        await tap(tester, 'shadow-preset-Dura');
        expect(c.shadows('text').last.blur, 0);
        await tap(tester, 'shadow-cancel');
        expect(c.shadows('text').length, 1);
        await tap(tester, 'lab-undo');
        expect(c.shadows('text').first.blur, 16);
        expect(c.shadows('text').first.gradient, isNull);
        await tap(tester, 'lab-redo');
        expect(c.shadows('text').first.blur, 24);
        await tap(tester, 'lab-compare');
        await tap(tester, 'lab-zoom-in');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}

Future<void> tap(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> field(WidgetTester t, String key, String value) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.enterText(f, value);
  await t.testTextInput.receiveAction(TextInputAction.done);
  await t.pumpAndSettle();
}
