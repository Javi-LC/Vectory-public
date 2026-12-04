import '../core/export/document_export.dart';
import '../core/persistence/document_store.dart';
import 'editor_controller.dart';

final class DocumentBootstrapResult {
  const DocumentBootstrapResult({required this.controller, this.warning});

  final EditorController controller;
  final String? warning;
}

/// Reads the initial file before exposing an editable session. An unreadable
/// file must never be replaced by the controller's default sample document.
Future<DocumentBootstrapResult> bootstrapDocument({
  DocumentStore? documentStore,
  DocumentExportService? exportService,
}) async {
  final controller = EditorController(
    documentStore: documentStore,
    exportService: exportService,
  );
  if (documentStore == null) {
    return DocumentBootstrapResult(controller: controller);
  }
  await controller.loadFromStore(
    discardUnsavedChanges: true,
    recoverAutosave: true,
  );
  if (controller.persistencePhase != PersistencePhase.failed) {
    // `empty` confirms no persisted file exists; creating the first file is safe.
    return DocumentBootstrapResult(controller: controller);
  }
  controller.dispose();
  return DocumentBootstrapResult(
    controller: EditorController(exportService: exportService),
    warning:
        'No se pudo abrir el documento local. Guardado desactivado para '
        'proteger los archivos existentes. Reinicia después de resolver el '
        'problema.',
  );
}
