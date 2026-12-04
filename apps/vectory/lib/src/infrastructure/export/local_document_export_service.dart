import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../core/export/document_export.dart';
import '../../core/export/svg_document_encoder.dart';
import '../../core/model/vectory_document.dart';
import 'flutter_png_document_encoder.dart';

final class ExportDirectory {
  const ExportDirectory({
    required this.directory,
    required this.label,
    required this.isFallback,
  });

  final Directory directory;
  final String label;
  final bool isFallback;
}

final class LocalDocumentExportService implements DocumentExportService {
  LocalDocumentExportService({
    required List<ExportDirectory> directories,
    this.pngEncoder = const FlutterPngDocumentEncoder(),
    this.svgEncoder = const SvgDocumentEncoder(),
    DateTime Function()? clock,
  }) : _directories = List.unmodifiable(directories),
       _clock = clock ?? DateTime.now {
    if (directories.isEmpty) {
      throw ArgumentError.value(
        directories,
        'directories',
        'must not be empty',
      );
    }
  }

  final List<ExportDirectory> _directories;
  final PngDocumentEncoder pngEncoder;
  final SvgDocumentEncoder svgEncoder;
  final DateTime Function() _clock;

  @override
  Future<DocumentExportResult> export(
    VectoryDocument document,
    DocumentExportFormat format,
  ) async {
    final bytes = await _encode(document.activeArtboard, format);
    Object? lastError;
    for (final target in _directories) {
      try {
        final file = await _write(
          directory: target.directory,
          bytes: bytes,
          basename: _basename(document, format),
        );
        return DocumentExportResult(
          format: format,
          path: file.path,
          locationLabel: target.label,
          usedFallbackLocation: target.isFallback,
        );
      } on FileSystemException catch (error) {
        lastError = error;
      }
    }
    throw FileSystemException(
      'No export directory was writable',
      null,
      lastError is FileSystemException ? lastError.osError : null,
    );
  }

  Future<Uint8List> _encode(Artboard artboard, DocumentExportFormat format) {
    return switch (format) {
      DocumentExportFormat.png => pngEncoder.encode(artboard),
      DocumentExportFormat.svg => Future.value(
        Uint8List.fromList(utf8.encode(svgEncoder.encode(artboard))),
      ),
    };
  }

  Future<File> _write({
    required Directory directory,
    required Uint8List bytes,
    required String basename,
  }) async {
    await directory.create(recursive: true);
    final separator = Platform.pathSeparator;
    final extensionOffset = basename.lastIndexOf('.');
    final stem = extensionOffset < 0
        ? basename
        : basename.substring(0, extensionOffset);
    final extension = extensionOffset < 0
        ? ''
        : basename.substring(extensionOffset);
    var suffix = 0;
    late File destination;
    do {
      final collisionSuffix = suffix == 0 ? '' : '-$suffix';
      destination = File(
        '${directory.path}$separator$stem$collisionSuffix$extension',
      );
      suffix++;
    } while (await destination.exists());

    final temporary = File('${destination.path}.tmp');
    RandomAccessFile? handle;
    try {
      handle = await temporary.open(mode: FileMode.write);
      await handle.writeFrom(bytes);
      await handle.flush();
      await handle.close();
      handle = null;
      return await temporary.rename(destination.path);
    } finally {
      await handle?.close();
      if (await temporary.exists()) {
        await temporary.delete();
      }
    }
  }

  String _basename(VectoryDocument document, DocumentExportFormat format) {
    final safeId = document.id
        .replaceAll(RegExp('[^A-Za-z0-9_-]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final date = _clock().toUtc();
    final timestamp =
        '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}-'
        '${date.hour.toString().padLeft(2, '0')}'
        '${date.minute.toString().padLeft(2, '0')}'
        '${date.second.toString().padLeft(2, '0')}';
    final prefix = safeId.isEmpty ? 'vectory' : safeId;
    return '$prefix-r${document.revision}-$timestamp.${format.extension}';
  }
}
