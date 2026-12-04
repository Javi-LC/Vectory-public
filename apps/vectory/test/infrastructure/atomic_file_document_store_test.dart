import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_codec.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/infrastructure/persistence/atomic_file_document_store.dart';

void main() {
  late Directory directory;
  late AtomicFileDocumentStore store;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('vectory-store-test-');
    store = AtomicFileDocumentStore(directory: directory);
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('atomically saves and loads the primary document', () async {
    final document = VectoryDocument.sample();

    await store.save(document);
    final loaded = await store.load();

    expect(loaded?.document, document);
    expect(loaded?.source, StoredDocumentSource.primary);
    expect(await store.primaryFile.exists(), isTrue);
    expect(await store.temporaryFile.exists(), isFalse);
    expect(await store.backupFile.exists(), isFalse);
  });

  test('keeps the previous valid revision as a backup', () async {
    final original = VectoryDocument.sample();
    final updated = _moveShape(original, const Vec2(260, 210));

    await store.save(original);
    await store.save(updated);

    expect(await store.backupFile.exists(), isTrue);
    final backup = const DocumentCodec().decode(
      await store.backupFile.readAsString(),
    );
    expect(backup, original);
    expect((await store.load())?.document, updated);
  });

  test('selects a newer valid temporary write after interruption', () async {
    final original = VectoryDocument.sample();
    final updated = _moveShape(original, const Vec2(260, 210));
    await store.save(original);
    await store.temporaryFile.writeAsString(
      const DocumentCodec().encode(updated),
      flush: true,
    );

    final loaded = await store.load();

    expect(loaded?.document, updated);
    expect(loaded?.source, StoredDocumentSource.temporary);
    expect(loaded?.wasRecovered, isTrue);
  });

  test('falls back to backup when the primary copy is corrupt', () async {
    final original = VectoryDocument.sample();
    final updated = _moveShape(original, const Vec2(260, 210));
    await store.save(original);
    await store.save(updated);
    await store.primaryFile.writeAsString('{corrupt', flush: true);

    final loaded = await store.load();

    expect(loaded?.document, original);
    expect(loaded?.source, StoredDocumentSource.backup);
  });

  test('reports failure when every existing copy is invalid', () async {
    await directory.create(recursive: true);
    await store.primaryFile.writeAsString('{broken');
    await store.backupFile.writeAsString('{also broken');

    expect(store.load, throwsA(isA<DocumentStoreException>()));
  });

  test('rejects oversized input before decoding it', () async {
    final boundedStore = AtomicFileDocumentStore(
      directory: directory,
      maxDocumentBytes: 64,
    );
    await directory.create(recursive: true);
    await boundedStore.primaryFile.writeAsString('x' * 65);

    expect(boundedStore.load, throwsA(isA<DocumentStoreException>()));
    expect(
      () => boundedStore.save(VectoryDocument.sample()),
      throwsA(isA<DocumentStoreException>()),
    );
  });
}

VectoryDocument _moveShape(VectoryDocument document, Vec2 position) {
  final shape = document.nodeById('shape-1')!;
  return document.replaceNode(shape.movedTo(position));
}
