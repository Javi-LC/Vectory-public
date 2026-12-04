import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  for (final size in [const Size(1200, 800), const Size(393, 852)]) {
    _recoveryTestWidgets(
      'recovery protects edits without claiming manual save at $size',
      (tester) async {
        final store = _RecoveryStore();
        final controller = await _mount(tester, store, size: size);
        controller.addText();
        final committed = controller.document;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1999));
        expect(store.recoveryWrites, 0);
        await tester.pump(const Duration(milliseconds: 1));
        await tester.pumpAndSettle();

        expect(store.recovery, same(committed));
        expect(store.manualWrites, 0);
        expect(controller.hasUnsavedChanges, isTrue);
        expect(find.byKey(const Key('unsaved-indicator')), findsOneWidget);
        final status = find.byKey(const Key('recovery-status-button'));
        expect(status, findsOneWidget);
        expect(
          tester.widget<IconButton>(status).tooltip,
          controller.recoveryMessage,
        );
        final bounds = tester.getRect(status);
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(size.width));
        expect(bounds.bottom, lessThanOrEqualTo(size.height));
        await tester.tap(status);
        await tester.pumpAndSettle();
        expect(find.text(controller.recoveryMessage), findsOneWidget);
        expect(store.recoveryWrites, 1);
        expect(controller.hasUnsavedChanges, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    _recoveryTestWidgets(
      'recovery failure offers an accessible retry at $size',
      (tester) async {
        final store = _RecoveryStore()..failRecovery = true;
        final controller = await _mount(tester, store, size: size);
        controller.addText();
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();

        expect(controller.recoveryPhase, RecoveryPhase.failed);
        final status = find.byKey(const Key('recovery-status-button'));
        expect(
          tester.widget<IconButton>(status).tooltip,
          contains('No se pudo proteger'),
        );
        expect(
          find.descendant(
            of: status,
            matching: find.byIcon(Icons.warning_amber_rounded),
          ),
          findsOneWidget,
        );
        expect(controller.hasUnsavedChanges, isTrue);
        // A failed snapshot does not retry indefinitely while the app is idle.
        await tester.pump(const Duration(seconds: 20));
        expect(store.recoveryWrites, 1);
        store.failRecovery = false;
        await tester.tap(status);
        await tester.pumpAndSettle();

        expect(store.recoveryWrites, 2);
        expect(store.recovery, same(controller.document));
        expect(controller.recoveryPhase, RecoveryPhase.saved);
        expect(find.text(controller.recoveryMessage), findsOneWidget);
        expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
        expect(store.manualWrites, 0);
        expect(find.byKey(const Key('unsaved-indicator')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  _recoveryTestWidgets(
    'Windows discard clears recovery and keeps its worker paused',
    (tester) async {
      final store = _RecoveryStore();
      final controller = await _mount(tester, store, windows: true);
      var closeCalls = 0;
      _mockWindow(tester, () => closeCalls++);
      controller.addText();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(store.recovery, isNotNull);
      await tester.tap(find.byKey(const Key('window-close-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar sin guardar'));
      await tester.pumpAndSettle();

      expect(closeCalls, 1);
      expect(store.clears, 1);
      expect(store.recovery, isNull);
      final writesAtClose = store.recoveryWrites;
      // Native close can complete before Flutter unmounts the editor.
      await tester.pump(const Duration(seconds: 12));
      await tester.pumpAndSettle();
      expect(store.recoveryWrites, writesAtClose);
      expect(store.recovery, isNull);
      expect(store.manualWrites, 0);
      expect(tester.takeException(), isNull);
    },
  );

  _recoveryTestWidgets('cancelled Windows close resumes pending recovery', (
    tester,
  ) async {
    final store = _RecoveryStore();
    final controller = await _mount(tester, store, windows: true);
    var closeCalls = 0;
    _mockWindow(tester, () => closeCalls++);
    controller.addText();
    await tester.pump();
    await tester.tap(find.byKey(const Key('window-close-button')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 12));
    expect(store.recoveryWrites, 0);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(closeCalls, 0);
    expect(store.clears, 0);
    expect(store.recovery, same(controller.document));
    expect(controller.hasUnsavedChanges, isTrue);
    expect(store.manualWrites, 0);
    expect(tester.takeException(), isNull);
  });

  _recoveryTestWidgets(
    'background during preview protects the committed document',
    (tester) async {
      final store = _RecoveryStore();
      final controller = await _mount(tester, store);
      controller.addText();
      final committed = controller.document;
      expect(controller.beginColorEdit(), isTrue);
      controller.previewColor(const ArgbColor(0xffff00aa));
      final preview = controller.document;
      expect(preview, isNot(same(committed)));
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();

      expect(store.recovery, same(committed));
      expect(store.recovery, isNot(same(preview)));
      expect(controller.document, same(preview));
      expect(controller.isEditingColor, isTrue);
      expect(controller.hasUnsavedChanges, isTrue);
      expect(store.manualWrites, 0);
      controller.cancelDrag();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

void _recoveryTestWidgets(
  String description,
  Future<void> Function(WidgetTester) body,
) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      // WindowChrome must remove its native handler under the same platform
      // override that installed it; Flutter checks overrides before tearDown.
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}

Future<EditorController> _mount(
  WidgetTester tester,
  _RecoveryStore store, {
  Size size = const Size(1200, 800),
  bool windows = false,
}) async {
  debugDefaultTargetPlatformOverride = windows
      ? TargetPlatform.windows
      : size.width < 900
      ? TargetPlatform.android
      : TargetPlatform.windows;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final controller = EditorController(documentStore: store);
  addTearDown(controller.dispose);
  expect(
    await controller.loadFromStore(
      discardUnsavedChanges: true,
      recoverAutosave: true,
    ),
    isTrue,
  );
  await tester.pumpWidget(VectoryApp(controller: controller));
  await tester.pumpAndSettle();
  expect(controller.hasUnsavedChanges, isFalse);
  return controller;
}

void _mockWindow(WidgetTester tester, VoidCallback onClose) {
  const channel = MethodChannel('vectory/window_chrome');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
    call,
  ) async {
    if (call.method == 'close') onClose();
    return null;
  });
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });
}

final class _RecoveryStore implements DocumentStore, DocumentRecoveryStore {
  VectoryDocument primary = VectoryDocument.sample();
  VectoryDocument? recovery;
  bool failRecovery = false;
  int manualWrites = 0;
  int recoveryWrites = 0;
  int clears = 0;

  @override
  Future<StoredDocument?> load() async =>
      StoredDocument(document: primary, source: StoredDocumentSource.primary);

  @override
  Future<StoredDocument?> loadWithRecovery() async => load();

  @override
  Future<void> save(VectoryDocument document) async {
    manualWrites++;
    primary = document;
  }

  @override
  Future<void> saveRecovery(VectoryDocument document) async {
    recoveryWrites++;
    if (failRecovery) {
      throw const DocumentStoreException('Recovery unavailable');
    }
    recovery = document;
  }

  @override
  Future<void> clearRecovery({int? throughRevision}) async {
    clears++;
    if (throughRevision == null ||
        recovery != null && recovery!.revision <= throughRevision) {
      recovery = null;
    }
  }
}
