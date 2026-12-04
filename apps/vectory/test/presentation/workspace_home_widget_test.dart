import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/editor_workspace.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/presentation/editor_shell_style.dart';
import 'package:vectory/src/presentation/editor_workspace_home.dart';

void main() {
  testWidgets(
    'context actions duplicate real content and trash can restore it',
    (tester) async {
      _view(tester, const Size(1400, 1000));
      final workspace = await _workspace(tester);
      final project = workspace.home.projects.single;
      await _pump(tester, workspace);
      final card = find.byKey(ValueKey('home-project-${project.id}'));
      await tester.ensureVisible(card);
      var pointer = await tester.startGesture(
        tester.getCenter(card),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await pointer.up();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-item-duplicate')));
      await tester.pumpAndSettle();
      expect(workspace.home.projects, hasLength(2));
      expect(
        workspace.home.projects.first.artboard.nodes,
        project.artboard.nodes,
      );
      await tester.ensureVisible(card);
      pointer = await tester.startGesture(
        tester.getCenter(card),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await pointer.up();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-item-trash')));
      await tester.pumpAndSettle();
      expect(workspace.home.trashedProjects.single.id, project.id);
      await tester.tap(find.byKey(const ValueKey('home-rail-trash')));
      await tester.pumpAndSettle();
      expect(find.text('Espacio de trabajo'), findsOneWidget);
      expect(find.text('Proyectos recientes'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(ValueKey('home-restore-project-${project.id}')),
      );
      await tester.tap(
        find.byKey(ValueKey('home-restore-project-${project.id}')),
      );
      await tester.pumpAndSettle();
      expect(workspace.home.trashedProjects, isEmpty);
      expect(workspace.home.projects, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'folder expansion uses one desktop row and the filter clears cleanly',
    (tester) async {
      _view(tester, const Size(1400, 1000));
      final workspace = await _workspace(tester);
      for (var i = 0; i < 6; i++) {
        workspace.home.addFolder('Carpeta $i');
      }
      await _pump(tester, workspace);
      Finder cards() => find.byWidgetPredicate(
        (w) =>
            w is InkWell &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('home-folder-card-'),
      );
      expect(cards(), findsNWidgets(3));
      await tester.tap(find.byKey(const ValueKey('home-folder-show-more')));
      await tester.pumpAndSettle();
      expect(cards(), findsNWidgets(6));
      await tester.tap(find.byKey(const ValueKey('home-folder-show-less')));
      await tester.pumpAndSettle();
      expect(cards(), findsNWidgets(3));
      await tester.tap(find.byKey(const ValueKey('home-folder-filter-button')));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(ListView).last).height, 129);
      await tester.enterText(
        find.byKey(const ValueKey('home-folder-filter-search')),
        'Carpeta 5',
      );
      await tester.pumpAndSettle();
      final folder = workspace.home.folders.last;
      await tester.tap(find.byKey(ValueKey('home-filter-${folder.id}')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-location')),
          matching: find.text('Carpeta 5'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('home-folder-filter-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-clear-filters')));
      await tester.pumpAndSettle();
      expect(cards(), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'desktop keeps Lab layout, bounded cards and real document previews',
    (tester) async {
      _view(tester, const Size(1600, 1000));
      final workspace = await _workspace(tester);
      final a = workspace.home.addFolder('Marca');
      workspace.home.addFolder('Recursos');
      workspace.home.moveProject(workspace.home.projects.first, a.id);
      await _pump(tester, workspace);
      expect(find.text('Espacio de trabajo'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('home-breadcrumb-house')),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('home-sidebar'))).width,
        276,
      );
      expect(
        tester.getSize(find.byKey(ValueKey('home-folder-card-${a.id}'))).width,
        322,
      );
      expect(find.byType(Scrollbar), findsNothing);
      expect(
        find.byKey(const ValueKey('home-recent-edge-fade')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(ValueKey('home-folder-card-${a.id}')),
      );
      await tester.tap(find.byKey(ValueKey('home-folder-card-${a.id}')));
      await tester.pumpAndSettle();
      expect(find.text('Espacio de trabajo'), findsOneWidget);
      expect(find.text('Proyectos recientes'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-location')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow grids fill available width with two projects and aligned search',
    (tester) async {
      _view(tester, const Size(393, 1100));
      final workspace = await _workspace(tester);
      final folder = workspace.home.addFolder('Marca');
      final ids = <String>[];
      for (var i = 0; i < 5; i++) {
        ids.add(
          workspace.home
              .addProject(name: 'Proyecto $i', width: 480, height: 640)
              .id,
        );
      }
      await _pump(tester, workspace);
      final folderSize = tester.getSize(
        find.byKey(ValueKey('home-folder-card-${folder.id}')),
      );
      expect(folderSize.width, 357);
      final cards = [
        for (final project in workspace.home.projects)
          find.byKey(ValueKey('home-project-${project.id}')),
      ];
      cards.sort((a, b) {
        final pa = tester.getTopLeft(a), pb = tester.getTopLeft(b);
        final row = pa.dy.compareTo(pb.dy);
        return row == 0 ? pa.dx.compareTo(pb.dx) : row;
      });
      final first = cards[0];
      final second = cards[1];
      expect(tester.getSize(first).width, 170.5);
      expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
      expect(tester.getBottomRight(second).dx, 375);
      expect(
        tester.getBottomRight(find.byKey(const ValueKey('home-search'))).dx,
        tester
            .getBottomRight(find.byKey(const ValueKey('home-explorer-bar')))
            .dx,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'inline folder creation selects its original text without extra dialogs',
    (tester) async {
      _view(tester, const Size(1400, 950));
      final workspace = await _workspace(tester);
      await _pump(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('home-new-folder')));
      await tester.pumpAndSettle();
      final folder = workspace.home.folders.single;
      final field = find.descendant(
        of: find.byKey(ValueKey('home-rename-tree-folder-${folder.id}')),
        matching: find.byType(TextField),
      );
      final editor = tester.widget<TextField>(field);
      expect(
        editor.controller!.selection,
        const TextSelection(baseOffset: 0, extentOffset: 13),
      );
      expect(editor.decoration!.focusedBorder, InputBorder.none);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.enterText(field, 'Mi carpeta');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(workspace.home.folders.single.name, 'Mi carpeta');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'folder overflow pins creation only when needed and new names stay visible',
    (tester) async {
      _view(tester, const Size(1400, 600));
      final workspace = await _workspace(tester);
      for (var i = 0; i < 28; i++) {
        workspace.home.addFolder('Carpeta $i');
      }
      await _pump(tester, workspace);
      expect(
        find.byKey(const ValueKey('home-project-tree-fade')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('home-new-folder')));
      await tester.pumpAndSettle();
      final field = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Nueva carpeta',
      );
      expect(field, findsOneWidget);
      expect(tester.getTopLeft(field).dy, greaterThan(0));
      expect(tester.getBottomRight(field).dy, lessThan(600));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'list mode affects folders and projects and survives opening a document',
    (tester) async {
      _view(tester, const Size(1400, 1000));
      final workspace = await _workspace(tester);
      final folder = workspace.home.addFolder('Marca');
      final project = workspace.home.addProject(
        name: 'Cartel',
        width: 480,
        height: 640,
      );
      await _pump(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('home-view-list')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('home-list-folder-${folder.id}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('home-list-project-${project.id}')),
        findsOneWidget,
      );
      expect(find.text('480 × 640 px'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(ValueKey('home-list-project-${project.id}')),
      );
      await tester.tap(find.byKey(ValueKey('home-list-project-${project.id}')));
      await tester.pumpAndSettle();
      expect(workspace.active, same(project.controller));
      workspace.showHome();
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('home-list-project-${project.id}')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'drawer resets across the desktop breakpoint without a stale close icon',
    (tester) async {
      _view(tester, const Size(393, 852));
      final workspace = await _workspace(tester);
      await _pump(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('home-open-tree')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('home-close-tree')), findsOneWidget);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(1400, 950);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-close-tree')), findsNothing);
      tester.view.physicalSize = const Size(393, 852);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-close-tree')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'import stays in the dropdown and validates real JSON before opening',
    (tester) async {
      _view(tester, const Size(1400, 950));
      final workspace = await _workspace(tester);
      final source = const DocumentCodec().encode(
        workspace.documents.first.document,
      );
      await _pump(tester, workspace);
      await tester.tap(find.byKey(const ValueKey('home-create-project')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-import-project')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('home-import-source')),
        'broken',
      );
      await tester.tap(find.byKey(const ValueKey('home-confirm-import')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-import-error')), findsOneWidget);
      expect(workspace.documents, hasLength(1));
      await tester.enterText(
        find.byKey(const ValueKey('home-import-source')),
        source,
      );
      await tester.tap(find.byKey(const ValueKey('home-confirm-import')));
      await tester.pumpAndSettle();
      expect(workspace.documents, hasLength(2));
      expect(workspace.isHome, isFalse);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<EditorWorkspace> _workspace(WidgetTester tester) async {
  final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
  addTearDown(workspace.dispose);
  await workspace.ready;
  return workspace;
}

Future<void> _pump(WidgetTester tester, EditorWorkspace workspace) async {
  workspace.showHome();
  await tester.pumpWidget(
    MaterialApp(
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        scrollbars: false,
      ),
      theme: ThemeData.dark().copyWith(extensions: [const EditorPanelColors()]),
      home: Scaffold(
        body: AnimatedBuilder(
          animation: workspace,
          builder: (context, _) => workspace.isHome
              ? EditorWorkspaceHome(workspace: workspace)
              : const Text('Documento abierto'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _view(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
