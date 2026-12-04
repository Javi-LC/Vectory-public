import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/editor_workspace.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/infrastructure/persistence/atomic_file_document_store.dart';

void main() {
  test(
    'draft-only projects are discovered dirty after a real disk restart',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'vectory-draft-workspace-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = AtomicFileDocumentStore(directory: directory);
      final workspace = EditorWorkspace(
        EditorController(documentStore: store),
        ownsInitial: true,
      );
      var disposed = false;
      addTearDown(() {
        if (!disposed) workspace.dispose();
      });
      await workspace.ready;
      final first = workspace.createDocument(name: 'Borrador con formas');
      first.addShape(ShapeKind.ellipse);
      final second = workspace.createDocument(name: 'Borrador con texto');
      second.addText();
      final firstDocument = first.document;
      final secondDocument = second.document;
      expect(await workspace.flushRecoveries(), isTrue);
      expect(first.hasUnsavedChanges, isTrue);
      expect(second.hasUnsavedChanges, isTrue);
      final firstStore =
          store.forDocument(firstDocument.id) as AtomicFileDocumentStore;
      final secondStore =
          store.forDocument(secondDocument.id) as AtomicFileDocumentStore;
      expect(await firstStore.primaryFile.exists(), isFalse);
      expect(await secondStore.primaryFile.exists(), isFalse);
      expect(await firstStore.recoveryFile.exists(), isTrue);
      expect(await secondStore.recoveryFile.exists(), isTrue);
      workspace.dispose();
      disposed = true;

      // New adapter and workspace instances force project discovery from files.
      final restartedStore = AtomicFileDocumentStore(directory: directory);
      final restarted = EditorWorkspace(
        EditorController(documentStore: restartedStore),
        ownsInitial: true,
      );
      addTearDown(restarted.dispose);
      await restarted.ready;
      final recovered = restarted.documents
          .where(
            (project) =>
                project.document.id == firstDocument.id ||
                project.document.id == secondDocument.id,
          )
          .toList();
      expect(recovered, hasLength(2));
      expect(recovered.every((project) => project.hasUnsavedChanges), isTrue);
      expect(
        recovered.every(
          (project) => project.recoveryPhase == RecoveryPhase.recovered,
        ),
        isTrue,
      );
      expect(recovered.every((project) => !project.needsRecovery), isTrue);
      expect(
        recovered
            .singleWhere((project) => project.document.id == firstDocument.id)
            .document,
        firstDocument,
      );
      expect(
        recovered
            .singleWhere((project) => project.document.id == secondDocument.id)
            .document,
        secondDocument,
      );
      expect(await firstStore.primaryFile.exists(), isFalse);
      expect(await secondStore.primaryFile.exists(), isFalse);
      expect(await restartedStore.load(), isNull);
    },
  );

  test(
    'an untouched new project is recoverable without a manual save',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'vectory-empty-draft-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = AtomicFileDocumentStore(directory: directory);
      final workspace = EditorWorkspace(
        EditorController(documentStore: store),
        ownsInitial: true,
      );
      addTearDown(workspace.dispose);
      await workspace.ready;
      final draft = workspace.createDocument(name: 'Proyecto todavía vacío');
      expect(draft.document.revision, 0);
      expect(await workspace.flushRecoveries(), isTrue);

      final catalog = await AtomicFileDocumentStore(directory: directory)
          .loadProjects();
      final stored = catalog.singleWhere(
        (entry) => entry.document.id == draft.document.id,
      );
      expect(stored.document, draft.document);
      expect(stored.source, StoredDocumentSource.recovery);
      expect(stored.lastSavedRevision, isNull);
      final projectStore =
          store.forDocument(draft.document.id) as AtomicFileDocumentStore;
      expect(await projectStore.primaryFile.exists(), isFalse);
      expect(draft.hasUnsavedChanges, isTrue);
    },
  );

  test('each tab protects its own content even after another tab is activated or closed', () async {
    final directory = await Directory.systemTemp.createTemp(
      'vectory-tab-recovery-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final store = AtomicFileDocumentStore(directory: directory);
    final workspace = EditorWorkspace(
      EditorController(documentStore: store),
      ownsInitial: true,
    );
    addTearDown(workspace.dispose);
    await workspace.ready;
    final first = workspace.createDocument(name: 'Primero');
    first.addShape(ShapeKind.ellipse);
    final firstSelection = first.selectedNodeId;
    final second = workspace.createDocument(name: 'Segundo');
    second.addText();
    final secondDocument = second.document;
    workspace.activate(first);
    first.nudgeSelected(x: 50, y: 20);
    final firstDocument = first.document;
    expect(workspace.closeTab(first), isTrue);
    expect(workspace.active, same(second));
    expect(await workspace.flushRecoveries(), isTrue);

    final firstStore =
        store.forDocument(firstDocument.id) as AtomicFileDocumentStore;
    final secondStore =
        store.forDocument(secondDocument.id) as AtomicFileDocumentStore;
    expect((await firstStore.loadWithRecovery())?.document, firstDocument);
    expect((await secondStore.loadWithRecovery())?.document, secondDocument);
    expect(second.document, same(secondDocument));
    expect(first.selectedNodeId, firstSelection);
    expect(first.canUndo, isTrue);
    expect(await firstStore.primaryFile.exists(), isFalse);
    expect(await secondStore.primaryFile.exists(), isFalse);

    // An explicit save of one tab cannot remove the other tab's journal.
    expect(await second.saveToStore(), isTrue);
    expect(await secondStore.recoveryFile.exists(), isFalse);
    expect((await secondStore.load())?.document, secondDocument);
    expect(
      (await firstStore.loadWithRecovery())?.source,
      StoredDocumentSource.recovery,
    );
    expect(first.hasUnsavedChanges, isTrue);
    expect(second.hasUnsavedChanges, isFalse);
    workspace.activate(first);
    expect(first.document, same(firstDocument));
  });
}
