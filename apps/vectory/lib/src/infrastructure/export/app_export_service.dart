import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'local_document_export_service.dart';

Future<LocalDocumentExportService> createAppExportService() async {
  final directories = <ExportDirectory>[];
  try {
    final downloads = await getDownloadsDirectory();
    if (downloads != null) {
      directories.add(
        ExportDirectory(
          directory: Directory(
            '${downloads.path}${Platform.pathSeparator}Vectory',
          ),
          label: Platform.isWindows
              ? 'Descargas/Vectory'
              : 'almacenamiento externo de Vectory',
          isFallback: false,
        ),
      );
    }
  } on Object {
    // The private application directory below remains available as fallback.
  }

  final documents = await getApplicationDocumentsDirectory();
  final fallback = Directory(
    '${documents.path}${Platform.pathSeparator}Vectory'
    '${Platform.pathSeparator}exports',
  );
  if (!directories.any(
    (candidate) => candidate.directory.path == fallback.path,
  )) {
    directories.add(
      ExportDirectory(
        directory: fallback,
        label: Platform.isAndroid
            ? 'almacenamiento privado de Vectory'
            : 'Documentos/Vectory/exports',
        isFallback: true,
      ),
    );
  }
  return LocalDocumentExportService(directories: directories);
}
