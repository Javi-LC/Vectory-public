import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/fill_library_controller.dart';
import 'package:vectory/src/core/library/fill_library.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/vectory_app.dart';
import 'package:vectory/src/presentation/editor_saved_colors.dart';

void main() {
  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets(
      'library saves pending color and reuses exact gradient across objects at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final gradient = SavedFill(
          const ArgbColor(0x40ffffff),
          FillGradient(
            kind: GradientKind.angular,
            angle: .7,
            center: const Vec2(.3, .6),
            stops: const [
              GradientStop(0, ArgbColor(0x80ff0000)),
              GradientStop(1, ArgbColor(0xff0000ff)),
            ],
          ),
        );
        final library = FillLibraryController();
        library.replace(
          nextId: 1,
          folders: [
            FillFolder(id: 'folder-0', name: 'Mis colores', fills: [gradient]),
          ],
          recents: [],
        );
        addTearDown(library.dispose);
        final controller = EditorController()..selectNode('shape-1');
        addTearDown(controller.dispose);
        final before = controller.document;
        await tester.pumpWidget(
          VectoryApp(controller: controller, fillLibrary: library),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            Key('${size.width >= 900 ? 'desktop' : 'mobile'}-tool-style'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('inspector-color-picker-button')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('color-value-hex')),
          '80ABCDEF',
        );
        await tester.ensureVisible(find.byKey(const Key('save-library-fill')));
        await tester.tap(find.byKey(const Key('save-library-fill')));
        await tester.pumpAndSettle();
        expect(
          library.library.folders.single.fills.last,
          const SavedFill(ArgbColor(0x80abcdef)),
        );
        expect(controller.document.revision, before.revision);
        expect(controller.canUndo, isFalse);
        await tester.ensureVisible(
          find.byKey(const Key('color-folder-folder-0')),
        );
        await tester.tap(find.byKey(const Key('color-folder-folder-0')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('library-fill-folder-0-0')),
        );
        await tester.tapAt(
          tester.getTopLeft(find.byKey(const Key('library-fill-folder-0-0'))) +
              const Offset(8, 8),
        );
        await tester.pumpAndSettle();
        expect(savedFillOf(controller.selectedNode), gradient);
        await tester.ensureVisible(find.byKey(const Key('color-picker-apply')));
        await tester.tap(find.byKey(const Key('color-picker-apply')));
        await tester.pumpAndSettle();
        expect(controller.document.revision, before.revision + 1);
        controller.undo();
        expect(controller.selectedNode, before.nodeById('shape-1'));
        controller.redo();
        controller.selectNode('text-1');
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('inspector-color-picker-button')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-color-picker-button')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('saved-colors-button')),
        );
        await tester.tap(find.byKey(const Key('saved-colors-button')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('color-folder-folder-0')),
        );
        await tester.tap(find.byKey(const Key('color-folder-folder-0')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('library-fill-folder-0-0')),
        );
        await tester.tapAt(
          tester.getTopLeft(find.byKey(const Key('library-fill-folder-0-0'))) +
              const Offset(8, 8),
        );
        await tester.pumpAndSettle();
        expect(savedFillOf(controller.selectedNode), gradient);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(controller.selectedNode, before.nodeById('text-1'));
        expect(library.library.folders.single.fills.length, 2);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'folder creation, rename, duplicate, deletion and library undo stay separate',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final library = FillLibraryController();
      addTearDown(library.dispose);
      final controller = EditorController()..selectNode('shape-1');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        VectoryApp(controller: controller, fillLibrary: library),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('desktop-tool-style')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('inspector-color-picker-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('saved-colors-button')));
      await tester.tap(find.byKey(const Key('saved-colors-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('new-color-folder')));
      await tester.tap(find.byKey(const Key('new-color-folder')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('library-folder-name')),
        'Marca',
      );
      await tester.tap(find.byKey(const Key('library-folder-submit')));
      await tester.pumpAndSettle();
      expect(library.library.folders.last.name, 'Marca');
      expect(controller.canUndo, isFalse);
      await tester.tap(find.byTooltip('Volver a carpetas'));
      await tester.pumpAndSettle();
      Future<void> folderMenu(String id, String action) async {
        final tile = find.byKey(Key('color-folder-$id'));
        await tester.ensureVisible(tile);
        await tester.tapAt(tester.getCenter(tile), buttons: 2);
        await tester.pumpAndSettle();
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
      }

      await folderMenu('folder-1', 'Cambiar nombre');
      await tester.enterText(
        find.byKey(const Key('library-folder-name')),
        'Identidad',
      );
      await tester.tap(find.byKey(const Key('library-folder-submit')));
      await tester.pumpAndSettle();
      expect(library.library.folders.last.name, 'Identidad');
      await folderMenu('folder-1', 'Duplicar carpeta');
      expect(library.library.folders.last.name, 'Copia de Identidad');
      await folderMenu('folder-1', 'Eliminar carpeta');
      expect(library.library.folders.map((folder) => folder.id), [
        'folder-0',
        'folder-2',
      ]);
      for (var i = 0; i < 4; i++) {
        await tester.ensureVisible(find.byKey(const Key('library-undo')));
        await tester.tap(find.byKey(const Key('library-undo')));
        await tester.pumpAndSettle();
      }
      expect(library.library.folders.length, 1);
      expect(controller.document.revision, 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'saved fill drag, move menu, deletion and undo retain every entry',
    (tester) async {
      const red = SavedFill(ArgbColor(0xffff0000));
      const blue = SavedFill(ArgbColor(0xff0000ff));
      final library = FillLibraryController();
      addTearDown(library.dispose);
      library.replace(
        nextId: 2,
        folders: [
          FillFolder(id: 'folder-0', name: 'Origen', fills: [red, blue]),
          FillFolder(id: 'folder-1', name: 'Destino', fills: []),
        ],
        recents: [],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: SingleChildScrollView(
                  child: AnimatedBuilder(
                    animation: library,
                    builder: (context, _) => EditorSavedColorsSection(
                      currentColor: red,
                      expanded: true,
                      onExpand: () {},
                      onColorSelected: (_) {},
                      library: library,
                      readCurrentFill: () => red,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('color-folder-folder-0')));
      await tester.pumpAndSettle();
      Future<void> drag(String from, String to) async {
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(Key(from))),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await gesture.moveTo(tester.getCenter(find.byKey(Key(to))));
        await tester.pump(const Duration(milliseconds: 100));
        await gesture.up();
        await tester.pumpAndSettle();
      }

      await drag('library-fill-folder-0-0', 'library-destination-folder-1');
      expect(library.library.folders.first.fills, [blue]);
      expect(library.library.folders.last.fills, [red]);
      await tester.tap(find.byKey(const Key('library-fill-menu-folder-1-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mover a Origen'));
      await tester.pumpAndSettle();
      expect(library.library.folders.first.fills, [blue, red]);
      expect(library.library.folders.last.fills, isEmpty);
      await tester.tap(find.byKey(const Key('library-destination-folder-0')));
      await tester.pumpAndSettle();
      await drag('library-fill-folder-0-1', 'library-fill-folder-0-0');
      expect(library.library.folders.first.fills, [red, blue]);
      await tester.tap(find.byKey(const Key('library-fill-menu-folder-0-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar relleno'));
      await tester.pumpAndSettle();
      expect(library.library.folders.first.fills, [blue]);
      await tester.tap(find.byKey(const Key('library-undo')));
      await tester.pumpAndSettle();
      expect(library.library.folders.first.fills, [red, blue]);
      expect(tester.takeException(), isNull);
    },
  );
}
