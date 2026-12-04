import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/core/persistence/document_store.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  const warning =
      'No se pudo abrir el documento local. Guardado desactivado para '
      'proteger los archivos existentes. Reinicia después de resolver el problema.';

  for (final size in [const Size(1200, 800), const Size(393, 852)]) {
    testWidgets('startup warning stays accessible at $size', (tester) async {
      _configureWindow(tester, size);
      final semantics = tester.ensureSemantics();
      final controller = EditorController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        VectoryApp(controller: controller, startupWarning: warning),
      );
      await tester.pumpAndSettle();

      final banner = find.byKey(const Key('startup-warning'));
      expect(banner, findsOneWidget);
      expect(find.text(warning), findsOneWidget);
      expect(tester.getSemantics(find.text(warning)).label, contains(warning));
      final liveRegion = find.descendant(
        of: banner,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      );
      expect(liveRegion, findsOneWidget);
      final bounds = tester.getRect(banner);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(size.width));
      expect(bounds.bottom, lessThan(size.height));
      expect(tester.takeException(), isNull);

      // The safety notice remains present while the session is used.
      controller.addText();
      await tester.pumpAndSettle();
      expect(banner, findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('new edits during save prevent Windows close', (tester) async {
    _configureWindow(tester, const Size(1200, 800));
    var closeCalls = 0;
    _mockWindowChannel(tester, () => closeCalls++);
    final store = _PendingSaveStore();
    final controller = EditorController(documentStore: store);
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();

    await _chooseSaveAndClose(tester);
    expect(store.snapshot, isNotNull);
    expect(closeCalls, 0);
    final savedSnapshot = store.snapshot!;
    controller.addText();
    expect(controller.document.revision, greaterThan(savedSnapshot.revision));
    store.completion.complete();
    await tester.pumpAndSettle();

    expect(closeCalls, 0);
    expect(store.snapshot, same(savedSnapshot));
    expect(controller.hasUnsavedChanges, isTrue);
    expect(find.byKey(const Key('unsaved-indicator')), findsOneWidget);
    expect(
      find.text('Hay cambios nuevos sin guardar. Revisa antes de cerrar.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Windows closes after saving without newer edits', (
    tester,
  ) async {
    _configureWindow(tester, const Size(1200, 800));
    var closeCalls = 0;
    _mockWindowChannel(tester, () => closeCalls++);
    final store = _PendingSaveStore();
    final controller = EditorController(documentStore: store);
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();

    await _chooseSaveAndClose(tester);
    expect(store.snapshot, same(controller.document));
    expect(closeCalls, 0);
    store.completion.complete();
    await tester.pumpAndSettle();

    expect(closeCalls, 1);
    expect(controller.hasUnsavedChanges, isFalse);
    expect(find.byKey(const Key('unsaved-indicator')), findsNothing);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('native Windows close requests share the guarded close flow', (
    tester,
  ) async {
    _configureWindow(tester, const Size(1200, 800));
    var closeCalls = 0;
    _mockWindowChannel(tester, () => closeCalls++);
    final store = _PendingSaveStore();
    final controller = EditorController(documentStore: store);
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();

    final firstRequest = _sendNativeCloseRequest(tester);
    await tester.pumpAndSettle();
    final repeatedRequest = _sendNativeCloseRequest(tester);
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsOneWidget);
    expect(find.text('Guardar y cerrar'), findsOneWidget);
    expect(closeCalls, 0);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await Future.wait([firstRequest, repeatedRequest]);
    expect(closeCalls, 0);
    expect(controller.hasUnsavedChanges, isTrue);
    expect(find.text('Cambios sin guardar'), findsNothing);

    final saveRequest = _sendNativeCloseRequest(tester);
    await tester.pumpAndSettle();
    expect(find.text('Guardar y cerrar'), findsOneWidget);
    await tester.tap(find.text('Guardar y cerrar'));
    await tester.pumpAndSettle();
    expect(store.snapshot, same(controller.document));
    final requestWhileSaving = _sendNativeCloseRequest(tester);
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsNothing);
    expect(closeCalls, 0);

    store.completion.complete();
    await tester.pumpAndSettle();
    await Future.wait([saveRequest, requestWhileSaving]);
    expect(closeCalls, 1);
    expect(controller.hasUnsavedChanges, isFalse);
    expect(tester.takeException(), isNull);
    // Remove the native handler while the Windows override is still active.
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}

Future<void> _sendNativeCloseRequest(WidgetTester tester) {
  final reply = Completer<void>();
  tester.binding.channelBuffers.push(
    'vectory/window_chrome',
    const StandardMethodCodec().encodeMethodCall(
      const MethodCall('requestClose'),
    ),
    (_) => reply.complete(),
  );
  return reply.future;
}

void _configureWindow(WidgetTester tester, Size size) {
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    debugDefaultTargetPlatformOverride = null;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void _mockWindowChannel(WidgetTester tester, VoidCallback onClose) {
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

Future<void> _chooseSaveAndClose(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('window-close-button')));
  await tester.pumpAndSettle();
  expect(find.text('Guardar y cerrar'), findsOneWidget);
  await tester.tap(find.text('Guardar y cerrar'));
  await tester.pumpAndSettle();
}

final class _PendingSaveStore implements DocumentStore {
  final completion = Completer<void>();
  VectoryDocument? snapshot;

  @override
  Future<StoredDocument?> load() async => null;

  @override
  Future<void> save(VectoryDocument document) {
    snapshot = document;
    return completion.future;
  }
}
