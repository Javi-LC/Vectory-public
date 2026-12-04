import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/infrastructure/persistence/atomic_file_document_store.dart';

void main() {
  late Directory directory;
  late AtomicFileDocumentStore store;
  final original = VectoryDocument.sample();
  final edited = _move(original, 260);
  final newest = _move(edited, 310);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('vectory-recovery-test-');
    store = AtomicFileDocumentStore(directory: directory);
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test('empty storage has neither a manual save nor recovery', () async {
    expect(await store.loadWithRecovery(), isNull);
  });

  test(
    'recovery writes are independent from the manual save and backup',
    () async {
      await store.save(original);
      await store.save(edited);
      final mainBytes = await store.primaryFile.readAsBytes();
      final backupBytes = await store.backupFile.readAsBytes();

      await store.saveRecovery(newest);

      expect(await store.primaryFile.readAsBytes(), mainBytes);
      expect(await store.backupFile.readAsBytes(), backupBytes);
      expect((await store.load())?.document, edited);
      final recovered = await store.loadWithRecovery();
      expect(recovered?.document, newest);
      expect(recovered?.source, StoredDocumentSource.recovery);
      expect(recovered?.lastSavedRevision, edited.revision);
      expect(recovered?.wasRecovered, isTrue);
      expect(await store.recoveryTemporaryFile.exists(), isFalse);
    },
  );

  test(
    'draft-only storage remains dirty and does not create a manual save',
    () async {
      await store.saveRecovery(edited);

      final recovered = await store.loadWithRecovery();

      expect(recovered?.document, edited);
      expect(recovered?.lastSavedRevision, isNull);
      expect(recovered?.source, StoredDocumentSource.recovery);
      expect(await store.load(), isNull);
      expect(await store.primaryFile.exists(), isFalse);
    },
  );

  test('manual copy wins when recovery is older or identical', () async {
    await store.save(edited);
    await store.saveRecovery(original);
    expect(
      (await store.loadWithRecovery())?.source,
      StoredDocumentSource.primary,
    );

    await store.saveRecovery(edited);
    final loaded = await store.loadWithRecovery();
    expect(loaded?.document, edited);
    expect(loaded?.source, StoredDocumentSource.primary);
    expect(loaded?.lastSavedRevision, isNull);
  });

  test(
    'manual and recovery revision collision fails without rewriting files',
    () async {
      await store.save(edited);
      await store.saveRecovery(_move(original, 400));
      final before = await store.recoveryFile.readAsString();

      await expectLater(
        store.loadWithRecovery(),
        throwsA(isA<DocumentStoreException>()),
      );

      expect(await store.recoveryFile.readAsString(), before);
      expect((await store.load())?.document, edited);
    },
  );

  test('different document IDs fail closed regardless of revision', () async {
    await store.save(original);
    await store.saveRecovery(_withId(edited, 'other-document'));

    await expectLater(
      store.loadWithRecovery(),
      throwsA(isA<DocumentStoreException>()),
    );
    expect((await store.load())?.document, original);
  });

  test('valid recovery preserves unreadable manual storage', () async {
    await store.primaryFile.writeAsString('{broken manual');
    await store.saveRecovery(edited);

    final recovered = await store.loadWithRecovery();

    expect(recovered?.document, edited);
    expect(recovered?.lastSavedRevision, isNull);
    expect(await store.primaryFile.readAsString(), '{broken manual');
  });

  test('valid manual backup supplies lastSavedRevision for recovery', () async {
    await store.save(original);
    await store.save(edited);
    await store.primaryFile.writeAsString('{broken manual');
    await store.saveRecovery(newest);

    final recovered = await store.loadWithRecovery();

    expect(recovered?.document, newest);
    expect(recovered?.lastSavedRevision, original.revision);
    expect(await store.primaryFile.readAsString(), '{broken manual');
  });

  test(
    'unreadable recovery blocks loading even with a valid manual save',
    () async {
      await store.save(original);
      await store.recoveryFile.writeAsString('{broken recovery');

      await expectLater(
        store.loadWithRecovery(),
        throwsA(isA<DocumentStoreException>()),
      );
      await expectLater(
        store.saveRecovery(edited),
        throwsA(isA<DocumentStoreException>()),
      );

      expect(await store.recoveryFile.readAsString(), '{broken recovery');
      expect((await store.load())?.document, original);
    },
  );

  test('invalid manual copies without a recovery also fail closed', () async {
    await store.primaryFile.writeAsString('{broken');

    await expectLater(
      store.loadWithRecovery(),
      throwsA(isA<DocumentStoreException>()),
    );
  });

  test(
    'newer flushed recovery temporary is selected after interruption',
    () async {
      await store.saveRecovery(edited);
      await _write(store.recoveryTemporaryFile, newest);

      final recovered = await store.loadWithRecovery();

      expect(recovered?.document, newest);
      expect(recovered?.source, StoredDocumentSource.recovery);
      expect(await store.recoveryTemporaryFile.exists(), isTrue);
    },
  );

  test(
    'recovery backup survives an unreadable primary and partial temporary',
    () async {
      await store.saveRecovery(edited);
      await store.saveRecovery(newest);
      await store.recoveryFile.writeAsString('{broken');
      await store.recoveryTemporaryFile.writeAsString('{partial');

      final recovered = await store.loadWithRecovery();

      expect(recovered?.document, edited);
      expect(recovered?.source, StoredDocumentSource.recovery);
    },
  );

  test(
    'conflicting recovery copies fail instead of selecting by filename',
    () async {
      await store.saveRecovery(edited);
      await _write(store.recoveryTemporaryFile, _move(original, 450));

      await expectLater(
        store.loadWithRecovery(),
        throwsA(isA<DocumentStoreException>()),
      );
      await expectLater(
        store.saveRecovery(newest),
        throwsA(isA<DocumentStoreException>()),
      );
    },
  );

  test(
    'mismatched recovery backup identity fails even when primary is newer',
    () async {
      await store.saveRecovery(newest);
      await _write(
        store.recoveryBackupFile,
        _withId(original, 'other-document'),
      );

      await expectLater(
        store.loadWithRecovery(),
        throwsA(isA<DocumentStoreException>()),
      );
    },
  );

  test(
    'conditional cleanup keeps later recovery and unreadable copies',
    () async {
      await store.save(original);
      await store.saveRecovery(edited);
      await store.saveRecovery(newest);
      await store.recoveryTemporaryFile.writeAsString('{partial newer work');

      await store.clearRecovery(throughRevision: edited.revision);

      expect(await store.recoveryBackupFile.exists(), isFalse);
      expect(
        const DocumentCodec().decode(await store.recoveryFile.readAsString()),
        newest,
      );
      expect(
        await store.recoveryTemporaryFile.readAsString(),
        '{partial newer work',
      );
      expect((await store.load())?.document, original);
    },
  );

  test(
    'manual save cleanup removes only journal revisions it covers',
    () async {
      await store.saveRecovery(edited);
      await store.saveRecovery(newest);
      await store.save(newest);

      await store.clearRecovery(throughRevision: newest.revision);

      expect(await store.recoveryFile.exists(), isFalse);
      expect(await store.recoveryBackupFile.exists(), isFalse);
      expect(
        (await store.loadWithRecovery())?.source,
        StoredDocumentSource.primary,
      );
    },
  );

  test(
    'explicit discard removes all recovery copies but keeps manual files',
    () async {
      await store.save(original);
      await store.save(edited);
      await store.recoveryFile.writeAsString('{broken');
      await store.recoveryTemporaryFile.writeAsString('{partial');
      await _write(store.recoveryBackupFile, newest);

      await store.clearRecovery();

      expect(await store.recoveryFile.exists(), isFalse);
      expect(await store.recoveryTemporaryFile.exists(), isFalse);
      expect(await store.recoveryBackupFile.exists(), isFalse);
      expect((await store.load())?.document, edited);
      expect(
        const DocumentCodec().decode(await store.backupFile.readAsString()),
        original,
      );
    },
  );

  test(
    'recovery size limit rejects writes before touching existing journal',
    () async {
      await store.saveRecovery(original);
      final before = await store.recoveryFile.readAsBytes();
      final bounded = AtomicFileDocumentStore(
        directory: directory,
        maxDocumentBytes: 64,
      );

      await expectLater(
        bounded.loadWithRecovery(),
        throwsA(isA<DocumentStoreException>()),
      );
      await expectLater(
        bounded.saveRecovery(edited),
        throwsA(isA<DocumentStoreException>()),
      );
      await bounded.clearRecovery(throughRevision: newest.revision);

      expect(await store.recoveryFile.readAsBytes(), before);
    },
  );

  test('first oversized recovery write creates no journal', () async {
    final bounded = AtomicFileDocumentStore(
      directory: directory,
      maxDocumentBytes: 64,
    );

    await expectLater(
      bounded.saveRecovery(original),
      throwsA(isA<DocumentStoreException>()),
    );

    expect(await store.recoveryFile.exists(), isFalse);
    expect(await store.recoveryTemporaryFile.exists(), isFalse);
  });

  test('late older snapshot cannot replace newer recovery', () async {
    await store.saveRecovery(newest);
    await expectLater(
      store.saveRecovery(edited),
      throwsA(isA<DocumentStoreException>()),
    );

    expect((await store.loadWithRecovery())?.document, newest);
    expect(await store.recoveryBackupFile.exists(), isFalse);
  });

  test(
    'failed temporary open preserves the prior recovery and manual save',
    () async {
      await store.save(original);
      await store.saveRecovery(edited);
      final obstruction = await Directory(store.recoveryTemporaryFile.path)
          .create();

      await expectLater(
        store.saveRecovery(newest),
        throwsA(isA<FileSystemException>()),
      );

      expect((await store.load())?.document, original);
      expect((await store.loadWithRecovery())?.document, edited);
      await obstruction.delete();
      await store.saveRecovery(newest);
      expect((await store.loadWithRecovery())?.document, newest);
    },
  );

  test(
    'failed rotation leaves the flushed temporary available for recovery',
    () async {
      await store.save(original);
      await store.saveRecovery(edited);
      await Directory(store.recoveryBackupFile.path).create();

      await expectLater(
        store.saveRecovery(newest),
        throwsA(isA<FileSystemException>()),
      );

      expect((await store.load())?.document, original);
      expect(
        const DocumentCodec().decode(await store.recoveryFile.readAsString()),
        edited,
      );
      expect(
        const DocumentCodec().decode(
          await store.recoveryTemporaryFile.readAsString(),
        ),
        newest,
      );
      expect((await store.loadWithRecovery())?.document, newest);
    },
  );

  test(
    'saveRecovery rejects identity or content collision without rotation',
    () async {
      await store.saveRecovery(edited);
      await expectLater(
        store.saveRecovery(_move(original, 450)),
        throwsA(isA<DocumentStoreException>()),
      );
      await expectLater(
        store.saveRecovery(_withId(newest, 'other')),
        throwsA(isA<DocumentStoreException>()),
      );

      expect((await store.loadWithRecovery())?.document, edited);
      expect(await store.recoveryBackupFile.exists(), isFalse);
    },
  );

  test(
    'Home discovers primary, temporary and backup draft-only projects',
    () async {
      final projects = <VectoryDocument>[];
      for (var index = 0; index < 3; index++) {
        final project = _withId(edited, 'project-1700000000000-$index');
        projects.add(project);
        final sibling =
            store.forDocument(project.id) as AtomicFileDocumentStore;
        final file = [
          sibling.recoveryFile,
          sibling.recoveryTemporaryFile,
          sibling.recoveryBackupFile,
        ][index];
        await _write(file, project);
      }
      await File('${directory.path}/project-bad.vectory.json.recovery')
          .writeAsString('{ignored');

      final loaded = await store.loadProjects();

      expect(loaded.map((entry) => entry.document), unorderedEquals(projects));
      expect(
        loaded.every((entry) => entry.source == StoredDocumentSource.recovery),
        isTrue,
      );
    },
  );

  test(
    'Home merges manual and recovery files into one newest project',
    () async {
      final project = _withId(original, 'project-1700000000000-1');
      final sibling = store.forDocument(project.id) as AtomicFileDocumentStore;
      await sibling.save(project);
      await sibling.saveRecovery(_move(project, 260));
      await sibling.saveRecovery(_move(_move(project, 260), 310));

      final loaded = await store.loadProjects();

      expect(loaded, hasLength(1));
      expect(loaded.single.document.revision, project.revision + 2);
      expect(loaded.single.lastSavedRevision, project.revision);
    },
  );

  test(
    'Home refuses an unreadable journal instead of hiding draft work',
    () async {
      final project = _withId(original, 'project-1700000000000-1');
      final sibling = store.forDocument(project.id) as AtomicFileDocumentStore;
      await sibling.save(project);
      await sibling.recoveryFile.writeAsString('{broken');

      await expectLater(
        store.loadProjects(),
        throwsA(isA<DocumentStoreException>()),
      );
    },
  );

  test(
    'sibling instances serialize save, scan and cleanup without collisions',
    () async {
      final project = _withId(original, 'project-1700000000000-1');
      final first = store.forDocument(project.id) as AtomicFileDocumentStore;
      final second = store.forDocument(project.id) as AtomicFileDocumentStore;
      final next = _move(project, 260);
      final last = _move(next, 310);
      final operations = <Future<Object?>>[
        first.save(project),
        second.saveRecovery(next),
        first.saveRecovery(last),
        second.clearRecovery(throughRevision: next.revision),
        store.loadProjects(),
        expectLater(
          first.saveRecovery(next),
          throwsA(isA<DocumentStoreException>()),
        ),
      ];

      final results = await Future.wait(operations)
          .timeout(const Duration(seconds: 10));

      expect((results[4] as List<StoredDocument>).single.document, last);
      expect((await first.loadWithRecovery())?.document, last);
      expect((await first.load())?.document, project);
      expect(await first.recoveryTemporaryFile.exists(), isFalse);
      expect(await first.recoveryBackupFile.exists(), isFalse);
    },
  );

  test(
    'separate project journals remain isolated under concurrent writes',
    () async {
      final firstDocument = _withId(edited, 'project-1700000000000-1');
      final secondDocument = _withId(newest, 'project-1700000000000-2');
      final first =
          store.forDocument(firstDocument.id) as AtomicFileDocumentStore;
      final second =
          store.forDocument(secondDocument.id) as AtomicFileDocumentStore;

      await Future.wait([
        first.saveRecovery(firstDocument),
        second.saveRecovery(secondDocument),
      ]);
      await first.clearRecovery();

      expect(await first.loadWithRecovery(), isNull);
      expect((await second.loadWithRecovery())?.document, secondDocument);
    },
  );

  test(
    'failed queued operation releases queue for later discard and save',
    () async {
      await store.recoveryFile.writeAsString('{broken');
      final failed = expectLater(
        store.saveRecovery(edited),
        throwsA(isA<DocumentStoreException>()),
      );
      final discarded = store.clearRecovery();
      final saved = store.saveRecovery(newest);

      await Future.wait([failed, discarded, saved])
          .timeout(const Duration(seconds: 10));

      expect((await store.loadWithRecovery())?.document, newest);
    },
  );
}

VectoryDocument _move(VectoryDocument document, double x) =>
    document.replaceNode(document.nodeById('shape-1')!.movedTo(Vec2(x, 210)));

VectoryDocument _withId(VectoryDocument document, String id) => VectoryDocument(
  id: id,
  revision: document.revision,
  artboards: document.artboards,
);

Future<void> _write(File file, VectoryDocument document) =>
    file.writeAsString(const DocumentCodec().encode(document), flush: true);
