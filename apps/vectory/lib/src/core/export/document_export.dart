import 'dart:typed_data';

import '../model/vectory_document.dart';

enum DocumentExportFormat { png, svg }

extension DocumentExportFormatMetadata on DocumentExportFormat {
  String get extension => switch (this) {
    DocumentExportFormat.png => 'png',
    DocumentExportFormat.svg => 'svg',
  };

  String get label => switch (this) {
    DocumentExportFormat.png => 'PNG',
    DocumentExportFormat.svg => 'SVG',
  };
}

final class DocumentExportResult {
  const DocumentExportResult({
    required this.format,
    required this.path,
    required this.locationLabel,
    required this.usedFallbackLocation,
  });

  final DocumentExportFormat format;
  final String path;
  final String locationLabel;
  final bool usedFallbackLocation;
}

abstract interface class DocumentExportService {
  Future<DocumentExportResult> export(
    VectoryDocument document,
    DocumentExportFormat format,
  );
}

abstract interface class PngDocumentEncoder {
  Future<Uint8List> encode(Artboard artboard, {double scale = 1});
}
