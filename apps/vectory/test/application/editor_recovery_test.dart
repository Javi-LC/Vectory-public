import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';

void main() {
  for (final hasManualSave in [false, true]) {
    test('startup adopts recovery as dirty without repairing manual storage '
        '(manual save: $hasManualSave)', () async {
      final original = VectoryDocument.sample();
      final recovered = _move(original, 40);
      final store = _RecoveryStore()
        ..manual = hasManualSave ? original : null
        ..recovered = StoredDocument(
          document: recovered,
          source: StoredDocumentSource.recovery,
          lastSavedRevision: hasManualSave ? original.revision : null,
        );
      final controller = EditorController(documentStore: store);
      addTearDown(controller.dispose);

      expect(
        await controller.loadFromStore(
          discardUnsavedChanges: true,
          recoverAutosave: true,
        ),
        isTrue,
      );

      expect(store.recoveryLoads, 1);
      expect(store.manualLoads, 0);
      expect(controller.document, same(recovered));
      expect(controller.hasUnsavedChanges, isTrue);
      expect(controller.needsRecovery, isFalse);
      expect(controller.persistencePhase, PersistencePhase.recovered);
      expect(controller.recoveryPhase, RecoveryPhase.recovered);
      expect(controller.recoveryMessage, contains('Guarda'));
      expect(store.manualWrites, isEmpty);
      expect(store.clears, isEmpty);
      expect(store.manual, hasManualSave ? original : null);

      expect(await controller.saveToStore(), isTrue);
      expect(store.manualWrites, [recovered]);
      expect(store.clears, [recovered.revision]);
      expect(controller.hasUnsavedChanges, isFalse);
      expect(controller.needsRecovery, isFalse);
    });
  }

  test(
    'manual reopen bounds cleanup to the preceding session revision',
    () async {
      final original = VectoryDocument.sample();
      final store = _RecoveryStore()
        ..manual = original
        ..recovered = StoredDocument(
          document: _move(original, 20),
          source: StoredDocumentSource.recovery,
          lastSavedRevision: original.revision,
        );
      final controller = EditorController(documentStore: store);
      addTearDown(controller.dispose);

      expect(
        await controller.loadFromStore(discardUnsavedChanges: true),
        isTrue,
      );

      expect(controller.document, same(original));
      expect(controller.hasUnsavedChanges, isFalse);
      expect(store.manualLoads, 1);
      expect(store.recoveryLoads, 0);
      expect(store.clears, [original.revision]);
      expect(store.recovered?.document.revision, original.revision + 1);
      expect(store.manualWrites, isEmpty);
    },
  );

  test(
    'manual save clears only recovery revisions covered by its snapshot',
    () async {
      final store = _RecoveryStore()..manual = VectoryDocument.sample();
      final controller = EditorController(documentStore: store);
      addTearDown(controller.dispose);
      await controller.loadFromStore(
        discardUnsavedChanges: true,
        recoverAutosave: true,
      );
      controller.selectNode('shape-1');
      controller.nudgeSelected(x: 1, y: 0);
      final saving = controller.document;
      final saveResult = Completer<void>();
      store.nextSave = saveResult;
      final pending = controller.saveToStore();
      expect(store.manualWrites, [saving]);
      controller.nudgeSelected(x: 1, y: 0);
      final newer = controller.document;
      store.recovered = StoredDocument(
        document: newer,
        source: StoredDocumentSource.recovery,
        lastSavedRevision: saving.revision,
      );
      saveResult.complete();

      expect(await pending, isTrue);
      expect(store.clears, [saving.revision]);
      expect(store.recovered?.document, same(newer));
      expect(store.manual, same(saving));
      expect(controller.document, same(newer));
      expect(controller.hasUnsavedChanges, isTrue);
      expect(controller.persistenceMessage, contains('cambios posteriores'));
      expect(await controller.saveToStore(), isTrue);
      expect(store.manual, same(newer));
      expect(store.recovered, isNull);
      expect(controller.hasUnsavedChanges, isFalse);
    },
  );

  test(
    'failed recovery load preserves the current document and all stored copies',
    () async {
      final store = _RecoveryStore()
        ..manual = VectoryDocument.sample()
        ..failLoad = true;
      final controller = EditorController(documentStore: store);
      addTearDown(controller.dispose);
      final before = controller.document;

      expect(
        await controller.loadFromStore(
          discardUnsavedChanges: true,
          recoverAutosave: true,
        ),
        isFalse,
      );

      expect(controller.document, same(before));
      expect(controller.persistencePhase, PersistencePhase.failed);
      expect(controller.recoveryAvailable, isFalse);
      expect(store.manualWrites, isEmpty);
      expect(store.clears, isEmpty);
      expect(await controller.writeRecovery(), isFalse);
    },
  );

  for (final fail in [false, true]) {
    test('pending recovery load never adopts or notifies after dispose '
        '(failure: $fail)', () async {
      final store = _RecoveryStore();
      final loadResult = Completer<StoredDocument?>();
      store.nextLoad = loadResult;
      final controller = EditorController(documentStore: store);
      final before = controller.document;
      var notifications = 0;
      controller.addListener(() => notifications++);
      final pending = controller.loadFromStore(
        discardUnsavedChanges: true,
        recoverAutosave: true,
      );
      controller.dispose();
      final atDispose = notifications;
      if (fail) {
        loadResult.completeError(StateError('cannot read journal'));
      } else {
        loadResult.complete(
          StoredDocument(
            document: _move(before, 20),
            source: StoredDocumentSource.recovery,
          ),
        );
      }

      expect(await pending, isFalse);
      expect(controller.document, same(before));
      expect(notifications, atDispose);
      expect(store.manualWrites, isEmpty);
      expect(store.clears, isEmpty);
    });
  }
}

VectoryDocument _move(VectoryDocument document, double offset) {
  final node = document.nodeById('shape-1')!;
  return document.replaceNode(
    node.movedTo(Vec2(node.position.x + offset, node.position.y)),
  );
}

final class _RecoveryStore implements DocumentStore, DocumentRecoveryStore {
  VectoryDocument? manual;
  StoredDocument? recovered;
  final manualWrites = <VectoryDocument>[];
  final clears = <int?>[];
  int manualLoads = 0;
  int recoveryLoads = 0;
  bool failLoad = false;
  Completer<void>? nextSave;
  Completer<StoredDocument?>? nextLoad;

  @override
  Future<StoredDocument?> load() async {
    manualLoads++;
    final document = manual;
    return document == null
        ? null
        : StoredDocument(
            document: document,
            source: StoredDocumentSource.primary,
          );
  }

  @override
  Future<StoredDocument?> loadWithRecovery() async {
    recoveryLoads++;
    if (nextLoad case final pending?) return pending.future;
    if (failLoad) throw StateError('invalid recovery journal');
    return recovered ??
        (manual == null
            ? null
            : StoredDocument(
                document: manual!,
                source: StoredDocumentSource.primary,
              ));
  }

  @override
  Future<void> save(VectoryDocument document) async {
    manualWrites.add(document);
    final pending = nextSave;
    nextSave = null;
    if (pending != null) await pending.future;
    manual = document;
  }

  @override
  Future<void> saveRecovery(VectoryDocument document) async {
    recovered = StoredDocument(
      document: document,
      source: StoredDocumentSource.recovery,
      lastSavedRevision: manual?.revision,
    );
  }

  @override
  Future<void> clearRecovery({int? throughRevision}) async {
    clears.add(throughRevision);
    if (throughRevision == null ||
        (recovered?.document.revision ?? -1) <= throughRevision) {
      recovered = null;
    }
  }
}
