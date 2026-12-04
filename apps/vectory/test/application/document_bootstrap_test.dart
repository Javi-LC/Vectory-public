import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/document_bootstrap.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';

void main() {
  test(
    'loads the existing initial document without writing the sample',
    () async {
      final sample = VectoryDocument.sample();
      final existing = sample.replaceNode(
        sample.nodeById('shape-1')!.movedTo(const Vec2(310, 220)),
      );
      final store = _BootstrapStore(
        stored: StoredDocument(
          document: existing,
          source: StoredDocumentSource.primary,
        ),
      );

      final result = await bootstrapDocument(documentStore: store);
      addTearDown(result.controller.dispose);

      expect(result.controller.document, existing);
      expect(result.controller.hasUnsavedChanges, isFalse);
      expect(result.controller.persistencePhase, PersistencePhase.saved);
      expect(result.warning, isNull);
      expect(store.saveCount, 0);
    },
  );

  test('does not expose the sample before initial loading completes', () async {
    final pending = Completer<StoredDocument?>();
    final store = _BootstrapStore(pending: pending);
    var completed = false;
    final bootstrap = bootstrapDocument(documentStore: store).then((result) {
      completed = true;
      return result;
    });
    await Future<void>.delayed(Duration.zero);
    expect(completed, isFalse);
    expect(store.saveCount, 0);

    pending.complete(null);
    final result = await bootstrap;
    addTearDown(result.controller.dispose);
    expect(result.controller.persistencePhase, PersistencePhase.empty);
  });

  test('allows creating the initial file after confirmed absence', () async {
    final store = _BootstrapStore();
    final result = await bootstrapDocument(documentStore: store);
    addTearDown(result.controller.dispose);

    expect(result.warning, isNull);
    expect(result.controller.persistenceAvailable, isTrue);
    expect(store.saveCount, 0);
    expect(await result.controller.saveToStore(), isTrue);
    expect(store.saved, result.controller.document);
  });

  test('blocks writes after an unreadable initial file', () async {
    final store = _BootstrapStore(loadError: StateError('corrupt local file'));
    final result = await bootstrapDocument(documentStore: store);
    addTearDown(result.controller.dispose);

    expect(result.warning, contains('proteger los archivos existentes'));
    expect(result.controller.persistenceAvailable, isFalse);
    result.controller.addText();
    expect(await result.controller.saveToStore(), isFalse);
    expect(store.saveCount, 0);
  });

  test(
    'keeps recovery information and repairs the recovered content',
    () async {
      final document = VectoryDocument.sample();
      final store = _BootstrapStore(
        stored: StoredDocument(
          document: document,
          source: StoredDocumentSource.backup,
        ),
      );
      final result = await bootstrapDocument(documentStore: store);
      addTearDown(result.controller.dispose);

      expect(result.controller.document, document);
      expect(result.controller.persistencePhase, PersistencePhase.recovered);
      expect(
        result.controller.persistenceMessage,
        contains('copia de respaldo'),
      );
      expect(store.saved, document);
      expect(store.saveCount, 1);
    },
  );

  test('keeps a recovered session when repair fails', () async {
    final store = _BootstrapStore(
      stored: StoredDocument(
        document: VectoryDocument.sample(),
        source: StoredDocumentSource.temporary,
      ),
      saveError: StateError('read only'),
    );
    final result = await bootstrapDocument(documentStore: store);
    addTearDown(result.controller.dispose);

    expect(result.controller.persistenceAvailable, isTrue);
    expect(result.controller.persistencePhase, PersistencePhase.recovered);
    expect(
      result.controller.persistenceMessage,
      contains('no se pudo reparar'),
    );
    expect(result.warning, isNull);
  });

  test('supports an unavailable persistence adapter', () async {
    final result = await bootstrapDocument();
    addTearDown(result.controller.dispose);

    expect(result.controller.persistencePhase, PersistencePhase.unavailable);
    expect(await result.controller.saveToStore(), isFalse);
  });
}

final class _BootstrapStore implements DocumentStore {
  _BootstrapStore({this.stored, this.pending, this.loadError, this.saveError});

  final StoredDocument? stored;
  final Completer<StoredDocument?>? pending;
  final Object? loadError;
  final Object? saveError;
  int saveCount = 0;
  VectoryDocument? saved;

  @override
  Future<StoredDocument?> load() async {
    if (loadError case final error?) throw error;
    if (pending case final waiting?) return waiting.future;
    return stored;
  }

  @override
  Future<void> save(VectoryDocument document) async {
    saveCount++;
    if (saveError case final error?) throw error;
    saved = document;
  }
}
