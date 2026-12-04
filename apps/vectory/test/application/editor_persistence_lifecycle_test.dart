import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/document_export.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';

void main() {
  for (final fail in [false, true]) {
    test(
      'pending save completes safely after dispose (failure: $fail)',
      () async {
        final store = _PendingStore();
        final controller = EditorController(documentStore: store);
        var notifications = 0;
        controller.addListener(() => notifications++);
        final pending = controller.saveToStore();
        expect(store.saved, same(controller.document));
        controller.dispose();
        final notificationsAtDispose = notifications;
        if (fail) {
          store.saveResult.completeError(StateError('save failed'));
        } else {
          store.saveResult.complete();
        }
        expect(await pending, isFalse);
        expect(notifications, notificationsAtDispose);
        expect(controller.persistencePhase, PersistencePhase.saving);
        expect(await controller.saveToStore(), isFalse);
      },
    );

    test(
      'pending load never adopts a document after dispose (failure: $fail)',
      () async {
        final store = _PendingStore();
        final controller = EditorController(documentStore: store);
        final before = controller.document;
        final pending = controller.loadFromStore(discardUnsavedChanges: true);
        controller.dispose();
        if (fail) {
          store.loadResult.completeError(StateError('load failed'));
        } else {
          store.loadResult.complete(_stored(StoredDocumentSource.backup));
        }
        expect(await pending, isFalse);
        expect(controller.document, same(before));
        expect(store.saved, isNull);
        expect(controller.persistencePhase, PersistencePhase.loading);
        expect(
          await controller.loadFromStore(discardUnsavedChanges: true),
          isFalse,
        );
      },
    );

    test(
      'recovery repair completes safely after dispose (failure: $fail)',
      () async {
        final store = _PendingStore();
        final controller = EditorController(documentStore: store);
        final pending = controller.loadFromStore(discardUnsavedChanges: true);
        final recovered = _stored(StoredDocumentSource.backup);
        store.loadResult.complete(recovered);
        await store.saveStarted.future;
        expect(controller.document, same(recovered.document));
        controller.dispose();
        if (fail) {
          store.saveResult.completeError(StateError('repair failed'));
        } else {
          store.saveResult.complete();
        }
        expect(await pending, isFalse);
        expect(controller.persistencePhase, PersistencePhase.loading);
      },
    );

    test(
      'pending export completes safely after dispose (failure: $fail)',
      () async {
        final exporter = _PendingExporter();
        final controller = EditorController(exportService: exporter);
        final pending = controller.exportDocument(DocumentExportFormat.png);
        controller.dispose();
        if (fail) {
          exporter.result.completeError(StateError('export failed'));
        } else {
          exporter.result.complete(
            const DocumentExportResult(
              format: DocumentExportFormat.png,
              path: 'test.png',
              locationLabel: 'test',
              usedFallbackLocation: false,
            ),
          );
        }
        expect(await pending, isNull);
        expect(controller.exportPhase, ExportPhase.exporting);
        expect(
          await controller.exportDocument(DocumentExportFormat.png),
          isNull,
        );
      },
    );
  }
}

StoredDocument _stored(StoredDocumentSource source) => StoredDocument(
  document: VectoryDocument.sample().replaceNode(
    (VectoryDocument.sample().nodeById('shape-1')! as RectangleNode).copyWith(
      name: 'Recovered',
    ),
  ),
  source: source,
);

final class _PendingStore implements DocumentStore {
  final saveResult = Completer<void>();
  final saveStarted = Completer<void>();
  final loadResult = Completer<StoredDocument?>();
  VectoryDocument? saved;

  @override
  Future<void> save(VectoryDocument document) {
    saved = document;
    saveStarted.complete();
    return saveResult.future;
  }

  @override
  Future<StoredDocument?> load() => loadResult.future;
}

final class _PendingExporter implements DocumentExportService {
  final result = Completer<DocumentExportResult>();
  @override
  Future<DocumentExportResult> export(
    VectoryDocument document,
    DocumentExportFormat format,
  ) => result.future;
}
