import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/application/editor_workspace.dart';
import 'package:vectory/src/core/workspace/workspace_catalog.dart';
import 'package:vectory/src/infrastructure/persistence/atomic_file_document_store.dart';

void main() {
  test(
    'folders, names and trash survive restart without changing project files',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'vectory-home-store-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = AtomicFileDocumentStore(directory: directory);
      final workspace = EditorWorkspace(
        EditorController(documentStore: store),
        ownsInitial: true,
      );
      await workspace.ready;
      final folder = workspace.home.addFolder('Marca');
      final project = workspace.home.addProject(
        name: 'Cartel',
        width: 480,
        height: 640,
        folderId: folder.id,
      );
      expect(await project.controller.saveToStore(), isTrue);
      workspace.home.renameProject(project, 'Cartel final');
      workspace.home.trashFolder(folder);
      await workspace.home.flush();
      workspace.dispose();
      final restored = EditorWorkspace(
        EditorController(documentStore: store),
        ownsInitial: true,
      );
      addTearDown(restored.dispose);
      await restored.ready;
      expect(restored.home.trashFolders.single.name, 'Marca');
      final recovered = restored.home.trashedProjects.single;
      expect(recovered.name, 'Cartel final');
      expect(recovered.artboard.name, 'Cartel');
      expect(recovered.width, 480);
      expect(recovered.metadata.createdAt, isNotNull);
      expect(await store.loadProjects(), hasLength(1));
      restored.home.restoreFolder(restored.home.trashFolders.single);
      expect(restored.home.projects.map((p) => p.id), contains(project.id));
      await restored.home.flush();
    },
  );
  test(
    'catalog selects newer temporary data and falls back from invalid primary',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'vectory-home-recovery-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = AtomicFileDocumentStore(directory: directory);
      final old = WorkspaceCatalog(revision: 1);
      final recent = WorkspaceCatalog(
        revision: 2,
        folders: [const WorkspaceFolder(id: 'a', name: 'Recuperada')],
      );
      await store.saveWorkspaceCatalog(old);
      await File('${directory.path}/workspace.catalog.json.tmp')
          .writeAsString(recent.encode());
      expect((await store.loadWorkspaceCatalog())!.revision, 2);
      await File('${directory.path}/workspace.catalog.json')
          .writeAsString('broken');
      expect(
        (await store.loadWorkspaceCatalog())!.folders.single.name,
        'Recuperada',
      );
      await store.saveWorkspaceCatalog(recent);
      expect((await store.loadWorkspaceCatalog())!.revision, 2);
    },
  );
  test(
    'entirely unreadable catalog is reported instead of being treated as empty',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'vectory-home-invalid-',
      );
      addTearDown(() => directory.delete(recursive: true));
      await File('${directory.path}/workspace.catalog.json')
          .writeAsString('broken');
      final store = AtomicFileDocumentStore(directory: directory);
      await expectLater(
        store.loadWorkspaceCatalog(),
        throwsA(isA<Exception>()),
      );
    },
  );
}
