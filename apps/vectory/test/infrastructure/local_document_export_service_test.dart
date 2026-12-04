import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/export/document_export.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/export/local_document_export_service.dart';

void main() {
  test('writes an SVG atomically with a deterministic useful name', () async {
    final root = await Directory.systemTemp.createTemp('vectory-export-');
    addTearDown(() => root.delete(recursive: true));
    final service = LocalDocumentExportService(
      directories: [
        ExportDirectory(
          directory: root,
          label: 'test exports',
          isFallback: false,
        ),
      ],
      clock: () => DateTime.utc(2026, 9, 21, 12, 34, 56),
    );

    final result = await service.export(
      VectoryDocument.sample(),
      DocumentExportFormat.svg,
    );
    final collision = await service.export(
      VectoryDocument.sample(),
      DocumentExportFormat.svg,
    );

    expect(result.usedFallbackLocation, isFalse);
    expect(result.path, endsWith('document-1-r0-20260921-123456.svg'));
    expect(await File(result.path).readAsString(), contains('<svg'));
    expect(collision.path, endsWith('document-1-r0-20260921-123456-1.svg'));
    expect(
      root.listSync().whereType<File>().any(
        (file) => file.path.endsWith('.tmp'),
      ),
      isFalse,
    );
  });

  test('falls back when the preferred directory is not writable', () async {
    final root = await Directory.systemTemp.createTemp('vectory-export-');
    addTearDown(() => root.delete(recursive: true));
    final blocker = File('${root.path}${Platform.pathSeparator}blocker');
    await blocker.writeAsString('not a directory');
    final fallback = Directory('${root.path}${Platform.pathSeparator}fallback');
    final service = LocalDocumentExportService(
      directories: [
        ExportDirectory(
          directory: Directory(
            '${blocker.path}${Platform.pathSeparator}preferred',
          ),
          label: 'preferred',
          isFallback: false,
        ),
        ExportDirectory(
          directory: fallback,
          label: 'fallback',
          isFallback: true,
        ),
      ],
      pngEncoder: const _FakePngEncoder(),
    );

    final result = await service.export(
      VectoryDocument.sample(),
      DocumentExportFormat.png,
    );

    expect(result.usedFallbackLocation, isTrue);
    expect(await File(result.path).readAsBytes(), [1, 2, 3, 4]);
  });
}

final class _FakePngEncoder implements PngDocumentEncoder {
  const _FakePngEncoder();

  @override
  Future<Uint8List> encode(Artboard artboard, {double scale = 1}) async {
    return Uint8List.fromList([1, 2, 3, 4]);
  }
}
