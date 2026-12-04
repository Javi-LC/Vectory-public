import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/editor_workspace.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/persistence/atomic_file_document_store.dart';

void main() {
  test(
    'sibling projects save separately and are discoverable after restart',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'vectory-workspace-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = AtomicFileDocumentStore(directory: directory);
      final initial = EditorController(documentStore: store);
      final workspace = EditorWorkspace(initial, ownsInitial: true);
      addTearDown(workspace.dispose);
      await workspace.ready;
      final first = workspace.createDocument(name: 'Uno');
      first.addShape(ShapeKind.ellipse);
      final second = workspace.createDocument(name: 'Dos');
      second.addText();
      expect(
        await first.saveToStore(),
        isTrue,
        reason: first.persistenceMessage,
      );
      expect(await second.saveToStore(), isTrue);
      final loaded = await store.loadProjects();
      expect(loaded.map((entry) => entry.document.id).toSet(), {
        first.document.id,
        second.document.id,
      });
      expect(await store.load(), isNull);
      final restarted = EditorController(documentStore: store);
      addTearDown(restarted.dispose);
      final projects = await restarted.loadWorkspaceProjects();
      addTearDown(() {
        for (final project in projects) {
          project.dispose();
        }
      });
      expect(projects, hasLength(2));
      expect(projects.every((project) => !project.hasUnsavedChanges), isTrue);
      expect(
        projects
            .singleWhere((p) => p.document.id == first.document.id)
            .document,
        first.document,
      );
      expect(() => store.forDocument('../escape'), throwsArgumentError);
    },
  );
}
