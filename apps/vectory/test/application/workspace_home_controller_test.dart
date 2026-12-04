import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/editor_workspace.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/core/workspace/workspace_catalog.dart';

void main() {
  test(
    'folder operations are separate from document commands and prevent cycles',
    () async {
      final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
      addTearDown(workspace.dispose);
      await workspace.ready;
      final home = workspace.home;
      final document = workspace.documents.first.document;
      final parent = home.addFolder('Marca');
      final child = home.addFolder('Campaña', parentId: parent.id);
      expect(home.canMoveFolder(parent, child.id), isFalse);
      expect(() => home.moveFolder(parent, child.id), throwsArgumentError);
      home.renameFolder(child, 'Recursos');
      home.moveFolder(child, null);
      expect(
        home.folders.singleWhere((f) => f.id == child.id).parentId,
        isNull,
      );
      expect(
        home.folders.singleWhere((f) => f.id == child.id).name,
        'Recursos',
      );
      expect(workspace.documents.first.document, same(document));
      expect(workspace.documents.first.canUndo, isFalse);
    },
  );

  test('create, rename and duplicate use actual content with independent identities', () async {
    final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
    addTearDown(workspace.dispose);
    await workspace.ready;
    final home = workspace.home;
    final folder = home.addFolder('Marca');
    final project = home.addProject(
      name: 'Cartel',
      width: 480,
      height: 640,
      folderId: folder.id,
    );
    project.controller.addShape(ShapeKind.ellipse);
    final document = project.controller.document;
    home.renameProject(project, 'Nuevo cartel');
    expect(home.projectName(project.controller), 'Nuevo cartel');
    expect(project.controller.document, same(document));
    final copy = home.duplicateProject(home.projectFor(project.controller));
    expect(copy.name, 'Nuevo cartel copia');
    expect(copy.id, isNot(project.id));
    expect(copy.folderId, folder.id);
    expect(copy.artboard.nodes, project.artboard.nodes);
    expect(copy.controller.canUndo, isFalse);
    expect(
      home.duplicateProject(home.projectFor(project.controller)).name,
      'Nuevo cartel copia 2',
    );
  });

  test('trashing a tree preserves documents and allows individual recovery to root', () async {
    final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
    addTearDown(workspace.dispose);
    await workspace.ready;
    final home = workspace.home;
    final root = home.addFolder('Marca');
    final child = home.addFolder('Recursos', parentId: root.id);
    final project = home.addProject(
      name: 'Uno',
      width: 100,
      height: 100,
      folderId: child.id,
    );
    project.controller.addText();
    final content = project.controller.document;
    expect(home.trashFolder(root), isTrue);
    expect(home.folders, isEmpty);
    expect(home.trashedProjects.single.id, project.id);
    expect(workspace.tabs, isNot(contains(project.controller)));
    home.restoreProject(project);
    expect(home.projectFor(project.controller).folderId, isNull);
    expect(home.isProjectTrashed(project.id), isFalse);
    home.restoreFolder(root);
    expect(home.folders, hasLength(2));
    expect(project.controller.document, same(content));
    expect(project.controller.canUndo, isTrue);
  });

  test('individual trash is independent of inherited trash and busy gestures are protected', () async {
    final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
    addTearDown(workspace.dispose);
    await workspace.ready;
    final home = workspace.home;
    final project = home.projects.first;
    project.controller.selectNode('shape-1');
    project.controller.beginSelectionMove();
    expect(home.trashProject(project), isFalse);
    project.controller.cancelDrag();
    expect(home.trashProject(project), isTrue);
    expect(home.projects, isEmpty);
    home.restoreProject(project);
    expect(home.projects.single.id, project.id);
  });

  test('JSON import preserves content, validates input and allocates a fresh session', () async {
    final workspace = EditorWorkspace(EditorController(), ownsInitial: true);
    addTearDown(workspace.dispose);
    await workspace.ready;
    final home = workspace.home;
    final original = workspace.documents.first;
    final imported = home.importProject(
      const DocumentCodec().encode(original.document),
    );
    expect(imported.id, isNot(original.document.id));
    expect(imported.artboard.nodes, original.document.activeArtboard.nodes);
    expect(imported.controller.canUndo, isFalse);
    final count = workspace.documents.length;
    expect(() => home.importProject('invalid'), throwsFormatException);
    expect(
      () => home.importProject('{}', folderId: 'missing'),
      throwsArgumentError,
    );
    expect(workspace.documents, hasLength(count));
  });

  test(
    'preview frames do not change metadata dates or schedule persistence',
    () async {
      final store = _MetadataStore();
      final initial = EditorController(documentStore: store)
        ..selectNode('shape-1');
      final workspace = EditorWorkspace(initial, ownsInitial: true);
      addTearDown(workspace.dispose);
      await workspace.ready;
      await workspace.home.flush();
      final generation = workspace.home.catalog.revision;
      initial.beginSelectionMove();
      for (var i = 0; i < 25; i++) {
        initial.updateDrag(Vec2(i.toDouble(), 5), bypassSnapping: true);
      }
      expect(workspace.home.catalog.revision, generation);
      initial.endDrag();
      expect(workspace.home.catalog.revision, generation + 1);
      expect(workspace.home.projects.single.modifiedAt, isNotNull);
      expect(workspace.home.projects.single.metadata.createdAt, isNull);
      await workspace.home.flush();
      expect(store.writes, hasLength(2));
    },
  );

  test(
    'failed catalog load is never silently overwritten, retry can recover',
    () async {
      final store = _MetadataStore()..failLoad = true;
      final workspace = EditorWorkspace(
        EditorController(documentStore: store),
        ownsInitial: true,
      );
      addTearDown(workspace.dispose);
      await workspace.ready;
      workspace.home.addFolder('Durante el fallo');
      await workspace.home.flush();
      expect(store.writes, isEmpty);
      expect(workspace.home.persistenceError, isNotNull);
      store.failLoad = false;
      await workspace.home.retryPersistence();
      expect(store.writes.single.folders.single.name, 'Durante el fallo');
      expect(workspace.home.persistenceError, isNull);
    },
  );

  test('startup merges local changes with loaded catalog without losing saved names', () async {
    final store = _MetadataStore()..pending = Completer<WorkspaceCatalog?>();
    final workspace = EditorWorkspace(
      EditorController(documentStore: store),
      ownsInitial: true,
    );
    addTearDown(workspace.dispose);
    final local = workspace.home.addFolder('Local');
    store.pending!.complete(
      WorkspaceCatalog(
        folders: [const WorkspaceFolder(id: 'saved', name: 'Guardada')],
        projects: [
          const WorkspaceProject(
            id: 'document-1',
            name: 'Proyecto guardado',
            folderId: 'saved',
          ),
        ],
      ),
    );
    await workspace.ready;
    expect(
      workspace.home.folders.map((f) => f.id),
      containsAll(['saved', local.id]),
    );
    expect(workspace.home.projects.single.name, 'Proyecto guardado');
    expect(workspace.home.projects.single.folderId, 'saved');
  });
}

class _MetadataStore implements DocumentStore, WorkspaceCatalogStore {
  bool failLoad = false;
  Completer<WorkspaceCatalog?>? pending;
  final writes = <WorkspaceCatalog>[];
  @override
  Future<StoredDocument?> load() async => null;
  @override
  Future<void> save(VectoryDocument document) async {}
  @override
  Future<WorkspaceCatalog?> loadWorkspaceCatalog() async {
    if (failLoad) throw StateError('unreadable');
    return pending?.future;
  }

  @override
  Future<void> saveWorkspaceCatalog(WorkspaceCatalog catalog) async =>
      writes.add(catalog);
}
