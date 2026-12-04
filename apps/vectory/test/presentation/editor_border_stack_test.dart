import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/fill_library_controller.dart';
import 'package:vectory/src/core/library/fill_library.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets(
      'multiple text borders, shared library and live pattern settings at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final fill = SavedFill(
          const ArgbColor(0x80ffffff),
          FillGradient(
            kind: GradientKind.radial,
            center: const Vec2(.3, .7),
            radius: .8,
            stops: const [
              GradientStop(0, ArgbColor(0xffff0000)),
              GradientStop(1, ArgbColor(0xff00ffff)),
            ],
          ),
        );
        final library = FillLibraryController()
          ..replace(
            nextId: 1,
            folders: [
              FillFolder(id: 'folder-0', name: 'Mis colores', fills: [fill]),
            ],
            recents: [],
          );
        addTearDown(library.dispose);
        final controller = EditorController()..selectNode('text-1');
        addTearDown(controller.dispose);
        final original = controller.selectedNode!;
        await tester.pumpWidget(
          VectoryApp(controller: controller, fillLibrary: library),
        );
        await tester.pumpAndSettle();
        await _tap(
          tester,
          size.width >= 900 ? 'desktop-tool-style' : 'mobile-tool-style',
        );
        await _tap(tester, 'inspector-border-add');
        expect(
          borderOf(controller.selectedNode!)!.textTarget,
          TextBorderTarget.glyphs,
        );
        expect(find.byKey(const Key('border-picker-apply')), findsNothing);
        await _tap(tester, 'border-text-target-frame');
        await _tap(tester, 'border-width-sides');
        await _field(tester, 'border-width-right', '5');
        await _tap(tester, 'border-text-target-glyphs');
        expect(borderOf(controller.selectedNode!)!.widths.isUniform, isTrue);
        await _tap(tester, 'border-color-button');
        expect(find.byKey(const Key('color-mode-linear')), findsOneWidget);
        expect(find.byKey(const Key('color-mode-radial')), findsOneWidget);
        expect(find.byKey(const Key('color-mode-angular')), findsOneWidget);
        expect(find.byKey(const Key('saved-library-view')), findsOneWidget);
        await _tap(tester, 'saved-colors-button');
        await _tap(tester, 'color-folder-folder-0');
        await tester.ensureVisible(
          find.byKey(const Key('library-fill-folder-0-0')),
        );
        await tester.tapAt(
          tester.getTopLeft(find.byKey(const Key('library-fill-folder-0-0'))) +
              const Offset(8, 8),
        );
        await tester.pumpAndSettle();
        expect(
          SavedFill(
            borderOf(controller.selectedNode!)!.color,
            borderOf(controller.selectedNode!)!.gradient,
          ),
          fill,
        );
        expect(gradientOf(controller.selectedNode!), gradientOf(original));
        await _tap(tester, 'color-picker-apply');
        expect(borderOf(controller.selectedNode!)!.color, fill.color);
        expect(borderOf(controller.selectedNode!)!.gradient, fill.gradient);
        await _tap(tester, 'border-picker-close');
        await _tap(tester, 'inspector-border-add');
        expect(bordersOf(controller.selectedNode!).length, 2);
        expect(
          bordersOf(controller.selectedNode!).last.alignment,
          BorderAlignment.outside,
        );
        await tester.ensureVisible(find.byKey(const Key('border-width-field')));
        await tester.enterText(
          find.byKey(const Key('border-width-field')),
          '10',
        );
        await _tap(tester, 'inspector-border-add');
        expect(bordersOf(controller.selectedNode!).length, 3);
        expect(bordersOf(controller.selectedNode!)[1].widths.top, 10);
        await _tap(tester, 'border-style-menu');
        await _tap(tester, 'border-style-dashed');
        await _field(tester, 'border-density', '175');
        await _field(tester, 'border-dash-length', '2.5');
        await _field(tester, 'border-gap-length', '1.25');
        await _tap(tester, 'border-cap-round');
        await _tap(tester, 'border-alignment-center');
        final border = bordersOf(controller.selectedNode!).last;
        expect(border.density, 1.75);
        expect(border.dashLength, 2.5);
        expect(border.gapLength, 1.25);
        expect(border.cap, BorderCap.round);
        expect(border.alignment, BorderAlignment.center);
        await _tap(tester, 'border-picker-close');
        final stack = bordersOf(controller.selectedNode!);
        await _tap(tester, 'inspector-border-remove-1');
        expect(bordersOf(controller.selectedNode!), [stack.first, stack.last]);
        controller.undo();
        await tester.pumpAndSettle();
        expect(bordersOf(controller.selectedNode!), stack);
        await _tap(tester, 'inspector-border-button');
        await _tap(tester, 'border-color-button');
        await _tap(tester, 'color-mode-solid');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          bordersOf(controller.selectedNode!).first.gradient,
          fill.gradient,
        );
        await _tap(tester, 'border-picker-close');
        expect(bordersOf(controller.selectedNode!), stack);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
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
