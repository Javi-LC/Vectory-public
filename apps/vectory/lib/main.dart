import 'package:flutter/material.dart';

import 'src/application/document_bootstrap.dart';
import 'src/core/export/document_export.dart';
import 'src/core/persistence/document_store.dart';
import 'src/infrastructure/export/app_export_service.dart';
import 'src/infrastructure/persistence/app_document_store.dart';
import 'src/presentation/vectory_app.dart';
import 'src/infrastructure/text_outline_font.dart';
import 'src/rendering/document_glass_renderer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ensureTextOutlineFont();
  final startupWarnings = <String>[];
  try {
    await ensureDocumentGlassProgram();
  } on Object catch (error) {
    debugPrint('Vectory glass preview unavailable: $error');
    startupWarnings.add(
      'La previsualización del cristal no está disponible. '
      'Sus propiedades se conservan en el proyecto.',
    );
  }
  DocumentStore? documentStore;
  DocumentExportService? exportService;
  try {
    documentStore = await createAppDocumentStore();
  } on Object catch (error) {
    debugPrint('Vectory persistence unavailable: $error');
    startupWarnings.add(
      'Guardado local no disponible. Los cambios sólo se conservarán durante '
      'esta sesión.',
    );
  }
  try {
    exportService = await createAppExportService();
  } on Object catch (error) {
    debugPrint('Vectory export unavailable: $error');
    startupWarnings.add('Exportación no disponible en esta sesión.');
  }
  final bootstrap = await bootstrapDocument(
    documentStore: documentStore,
    exportService: exportService,
  );
  if (bootstrap.warning case final warning?) startupWarnings.add(warning);
  runApp(
    VectoryApp(
      controller: bootstrap.controller,
      startupWarning: startupWarnings.isEmpty
          ? null
          : startupWarnings.join('\n'),
    ),
  );
}
