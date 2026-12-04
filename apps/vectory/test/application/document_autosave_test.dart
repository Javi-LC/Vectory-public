import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/document_autosave.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/export/document_export.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  testWidgets(
    'committed edits debounce for two seconds and stay manually dirty',
    (tester) async {
      final session = await _Session.open();
      session.controller.nudgeSelected(x: 1, y: 0);
      await tester.pump(const Duration(milliseconds: 1500));
      session.controller.nudgeSelected(x: 2, y: 0);
      await tester.pump(const Duration(milliseconds: 1999));
      expect(session.store.recoveryWrites, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(session.store.recoveryWrites, [session.controller.document]);
      expect(session.store.manualWrites, isEmpty);
      expect(session.controller.hasUnsavedChanges, isTrue);
      expect(session.controller.needsRecovery, isFalse);
      expect(session.controller.recoveryPhase, RecoveryPhase.saved);
      await tester.pump(const Duration(seconds: 30));
      expect(session.store.recoveryWrites, hasLength(1));
    },
  );

  testWidgets('continuous committed edits write within ten seconds', (
    tester,
  ) async {
    final session = await _Session.open();
    session.controller.nudgeSelected(x: 1, y: 0);
    for (var second = 1; second < 10; second++) {
      await tester.pump(const Duration(seconds: 1));
      session.controller.nudgeSelected(x: 1, y: 0);
      expect(session.store.recoveryWrites, isEmpty);
    }
    final latest = session.controller.document;
    await tester.pump(const Duration(milliseconds: 999));
    expect(session.store.recoveryWrites, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(session.store.recoveryWrites, [latest]);
  });

  testWidgets('selection notifications do not postpone an existing deadline', (
    tester,
  ) async {
    final session = await _Session.open();
    session.controller.nudgeSelected(x: 1, y: 0);
    await tester.pump(const Duration(milliseconds: 1500));
    session.controller.selectNode('text-1');
    await tester.pump(const Duration(milliseconds: 500));
    expect(session.store.recoveryWrites, [session.controller.document]);
    session.controller.selectNode(null);
    session.controller.selectNode('shape-1');
    await tester.pump(const Duration(seconds: 20));
    expect(session.store.recoveryWrites, hasLength(1));
  });

  testWidgets('selection and panel toggles never create document recovery', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
    });
    final session = await _Session.open();
    final before = session.controller.document;
    await tester.pumpWidget(VectoryApp(controller: session.controller));
    await tester.pumpAndSettle();
    for (final key in ['desktop-tool-move', 'layers-button', 'layers-button']) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    session.controller.selectNode('text-1');
    session.controller.selectNode(null);
    await tester.pump(const Duration(seconds: 20));
    expect(session.controller.document, same(before));
    expect(session.store.recoveryWrites, isEmpty);
    expect(session.store.manualWrites, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('preview frames never save until a gesture commits', (
    tester,
  ) async {
    final session = await _Session.open();
    final before = session.controller.document;
    expect(session.controller.beginColorEdit(), isTrue);
    for (var frame = 0; frame < 12; frame++) {
      session.controller.previewColor(ArgbColor(0xff000000 + frame));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(session.store.recoveryWrites, isEmpty);
    expect(session.controller.committedDocument, same(before));
    session.controller.endColorEdit();
    await tester.pump(const Duration(seconds: 2));
    expect(session.store.recoveryWrites, [session.controller.document]);
    expect(session.controller.document.revision, before.revision + 1);
  });

  testWidgets(
    'lifecycle flush writes the committed state preceding a preview',
    (tester) async {
      final session = await _Session.open();
      session.controller.nudgeSelected(x: 7, y: 0);
      final committed = session.controller.document;
      expect(session.controller.beginSelectionMove(), isTrue);
      session.controller.updateDrag(const Vec2(200, 100), bypassSnapping: true);
      final preview = session.controller.document;
      expect(preview, isNot(committed));
      expect(await session.autosave.flush(), isTrue);
      expect(session.store.recoveryWrites, [committed]);
      expect(session.controller.document, same(preview));
      expect(session.controller.isDragging, isTrue);
      session.controller.cancelDrag();
      await tester.pump(const Duration(seconds: 20));
      expect(session.store.recoveryWrites, hasLength(1));
    },
  );

  testWidgets('a long gesture defers pending timers until the gesture ends', (
    tester,
  ) async {
    final session = await _Session.open();
    session.controller.nudgeSelected(x: 7, y: 0);
    final committed = session.controller.document;
    expect(session.controller.beginSelectionMove(), isTrue);
    for (var frame = 0; frame < 12; frame++) {
      session.controller.updateDrag(
        Vec2(frame + 1.0, 10),
        bypassSnapping: true,
      );
      await tester.pump(const Duration(seconds: 1));
    }
    expect(session.store.recoveryWrites, isEmpty);
    session.controller.cancelDrag();
    await tester.pump(const Duration(milliseconds: 1999));
    expect(session.store.recoveryWrites, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(session.store.recoveryWrites, [committed]);
  });

  testWidgets(
    'new edits during a write schedule a later independent snapshot',
    (tester) async {
      final session = await _Session.open();
      final write = Completer<void>();
      session.store.nextRecovery = write;
      session.controller.nudgeSelected(x: 1, y: 0);
      final first = session.controller.document;
      await tester.pump(const Duration(seconds: 2));
      expect(session.controller.recoveryPhase, RecoveryPhase.saving);
      session.controller.nudgeSelected(x: 4, y: 0);
      final second = session.controller.document;
      await tester.pump(const Duration(seconds: 20));
      expect(session.store.recoveryWrites, [first]);
      write.complete();
      await tester.pump();
      expect(session.controller.needsRecovery, isTrue);
      await tester.pump(const Duration(milliseconds: 1999));
      expect(session.store.recoveryWrites, [first]);
      await tester.pump(const Duration(milliseconds: 1));
      expect(session.store.recoveryWrites, [first, second]);
      expect(session.controller.needsRecovery, isFalse);
    },
  );

  testWidgets(
    'failed writes remain visible without a retry loop; flush retries',
    (tester) async {
      final session = await _Session.open();
      session.store.failNextRecovery = true;
      session.controller.nudgeSelected(x: 1, y: 0);
      await tester.pump(const Duration(seconds: 2));
      expect(session.controller.recoveryPhase, RecoveryPhase.failed);
      expect(session.controller.recoveryMessage, contains('Reintenta'));
      expect(session.controller.needsRecovery, isTrue);
      expect(session.controller.hasUnsavedChanges, isTrue);
      session.controller.selectNode('text-1');
      await tester.pump(const Duration(minutes: 1));
      expect(session.store.recoveryWrites, hasLength(1));
      expect(await session.autosave.flush(), isTrue);
      expect(session.store.recoveryWrites, hasLength(2));
      expect(session.controller.recoveryPhase, RecoveryPhase.saved);
      expect(session.controller.hasUnsavedChanges, isTrue);
    },
  );

  testWidgets('a new committed edit can retry after a failed snapshot', (
    tester,
  ) async {
    final session = await _Session.open();
    session.store.failNextRecovery = true;
    session.controller.nudgeSelected(x: 1, y: 0);
    await tester.pump(const Duration(seconds: 2));
    session.controller.nudgeSelected(x: 1, y: 0);
    await tester.pump(const Duration(seconds: 2));
    expect(session.store.recoveryWrites, hasLength(2));
    expect(session.store.recoveryWrites.last, session.controller.document);
    expect(session.controller.recoveryPhase, RecoveryPhase.saved);
  });

  testWidgets('pause waits for accepted work; discard prevents later writes', (
    tester,
  ) async {
    final session = await _Session.open();
    final write = Completer<void>();
    session.store.nextRecovery = write;
    session.controller.nudgeSelected(x: 1, y: 0);
    await tester.pump(const Duration(seconds: 2));
    var paused = false;
    final pause = session.autosave.pause().then((_) => paused = true);
    session.controller.nudgeSelected(x: 1, y: 0);
    await tester.pump(const Duration(seconds: 20));
    expect(paused, isFalse);
    write.complete();
    await pause;
    expect(await session.controller.discardRecovery(), isTrue);
    expect(session.store.recovery, isNull);
    expect(session.controller.hasUnsavedChanges, isTrue);
    expect(session.controller.needsRecovery, isTrue);
    await tester.pump(const Duration(seconds: 20));
    expect(session.store.recoveryWrites, hasLength(1));
    expect(await session.autosave.flush(), isFalse);
    session.autosave.resume();
    await tester.pump(const Duration(milliseconds: 1999));
    expect(session.store.recoveryWrites, hasLength(1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(session.store.recoveryWrites, hasLength(2));
    expect(session.store.recovery, session.controller.document);
    session.controller.nudgeSelected(x: 1, y: 0);
    await tester.pump(const Duration(seconds: 2));
    expect(session.store.recoveryWrites, hasLength(3));
  });

  testWidgets('dispose cancels scheduled timers and detaches the listener', (
    tester,
  ) async {
    final session = await _Session.open();
    session.controller.nudgeSelected(x: 1, y: 0);
    session.autosave.dispose();
    await tester.pump(const Duration(seconds: 20));
    session.controller.nudgeSelected(x: 1, y: 0);
    await tester.pump(const Duration(seconds: 20));
    expect(session.store.recoveryWrites, isEmpty);
    expect(await session.autosave.flush(), isFalse);
  });

  testWidgets(
    'manual open without a main copy preserves pending draft protection',
    (tester) async {
      final store = _RecoveryStore()..manualMissing = true;
      final controller = EditorController(documentStore: store);
      expect(
        await controller.loadFromStore(
          discardUnsavedChanges: true,
          recoverAutosave: true,
        ),
        isFalse,
      );
      controller.selectNode('shape-1');
      final session = _Session(store, controller);
      addTearDown(session.dispose);
      controller.nudgeSelected(x: 12, y: 0);
      final edited = controller.document;
      await session.autosave.pause();

      expect(
        await controller.loadFromStore(discardUnsavedChanges: true),
        isFalse,
      );

      expect(controller.document, same(edited));
      expect(controller.hasUnsavedChanges, isTrue);
      expect(controller.needsRecovery, isTrue);
      expect(store.recoveryWrites, isEmpty);
      session.autosave.resume();
      expect(await session.autosave.flush(), isTrue);
      expect(store.recoveryWrites, [edited]);
      expect(controller.needsRecovery, isFalse);
      await tester.pump(const Duration(seconds: 20));
      expect(store.recoveryWrites, hasLength(1));
    },
  );

  testWidgets(
    'flush during an export defers the same snapshot without blocking autosave',
    (tester) async {
      final store = _RecoveryStore();
      final exporter = _PendingExporter();
      final controller = EditorController(
        documentStore: store,
        exportService: exporter,
      );
      expect(
        await controller.loadFromStore(
          discardUnsavedChanges: true,
          recoverAutosave: true,
        ),
        isTrue,
      );
      controller.selectNode('shape-1');
      final session = _Session(store, controller);
      addTearDown(session.dispose);
      controller.nudgeSelected(x: 12, y: 0);
      final edited = controller.document;
      final export = controller.exportDocument(DocumentExportFormat.png);
      expect(controller.exportPhase, ExportPhase.exporting);

      expect(await session.autosave.flush(), isFalse);
      expect(store.recoveryWrites, isEmpty);
      expect(controller.needsRecovery, isTrue);
      exporter.result.complete(
        const DocumentExportResult(
          format: DocumentExportFormat.png,
          path: 'test.png',
          locationLabel: 'test',
          usedFallbackLocation: false,
        ),
      );
      expect(await export, isNotNull);

      await tester.pump(const Duration(milliseconds: 1999));
      expect(store.recoveryWrites, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(controller.document, same(edited));
      expect(store.recoveryWrites, [edited]);
      expect(controller.needsRecovery, isFalse);
      expect(controller.hasUnsavedChanges, isTrue);
    },
  );

  for (final fail in [false, true]) {
    testWidgets(
      'pending recovery finishes safely after dispose (failure: $fail)',
      (tester) async {
        final session = await _Session.open();
        final write = Completer<void>();
        session.store.nextRecovery = write;
        var notifications = 0;
        session.controller.addListener(() => notifications++);
        session.controller.nudgeSelected(x: 1, y: 0);
        final pending = session.autosave.flush();
        session.dispose();
        final atDispose = notifications;
        if (fail) {
          write.completeError(StateError('recovery unavailable'));
        } else {
          write.complete();
        }
        expect(await pending, isFalse);
        await tester.pump(const Duration(seconds: 20));
        expect(notifications, atDispose);
        expect(session.store.recoveryWrites, hasLength(1));
      },
    );
  }
}

final class _Session {
  _Session(this.store, this.controller)
    : autosave = DocumentAutosave(controller);

  final _RecoveryStore store;
  final EditorController controller;
  final DocumentAutosave autosave;
  bool _disposed = false;

  static Future<_Session> open() async {
    final store = _RecoveryStore();
    final controller = EditorController(documentStore: store);
    expect(
      await controller.loadFromStore(
        discardUnsavedChanges: true,
        recoverAutosave: true,
      ),
      isTrue,
    );
    controller.selectNode('shape-1');
    final session = _Session(store, controller);
    addTearDown(session.dispose);
    return session;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    autosave.dispose();
    controller.dispose();
  }
}

final class _RecoveryStore implements DocumentStore, DocumentRecoveryStore {
  VectoryDocument manual = VectoryDocument.sample();
  VectoryDocument? recovery;
  final manualWrites = <VectoryDocument>[];
  final recoveryWrites = <VectoryDocument>[];
  Completer<void>? nextRecovery;
  bool failNextRecovery = false;
  bool manualMissing = false;

  @override
  Future<StoredDocument?> load() async => manualMissing
      ? null
      : StoredDocument(document: manual, source: StoredDocumentSource.primary);

  @override
  Future<StoredDocument?> loadWithRecovery() => load();

  @override
  Future<void> save(VectoryDocument document) async {
    manualWrites.add(document);
    manual = document;
  }

  @override
  Future<void> saveRecovery(VectoryDocument document) async {
    recoveryWrites.add(document);
    final pending = nextRecovery;
    nextRecovery = null;
    if (pending != null) await pending.future;
    if (failNextRecovery) {
      failNextRecovery = false;
      throw StateError('disk full');
    }
    recovery = document;
  }

  @override
  Future<void> clearRecovery({int? throughRevision}) async {
    if (throughRevision == null ||
        (recovery?.revision ?? -1) <= throughRevision) {
      recovery = null;
    }
  }
}

final class _PendingExporter implements DocumentExportService {
  final result = Completer<DocumentExportResult>();

  @override
  Future<DocumentExportResult> export(
    VectoryDocument document,
    DocumentExportFormat format,
  ) => result.future;
}
