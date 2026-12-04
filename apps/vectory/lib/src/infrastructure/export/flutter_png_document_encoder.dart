import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../core/export/document_export.dart';
import '../../core/model/vectory_document.dart';
import '../../rendering/document_canvas_renderer.dart';
import '../../rendering/document_glass_renderer.dart';
import '../../rendering/document_image_cache.dart';

final class FlutterPngDocumentEncoder implements PngDocumentEncoder {
  const FlutterPngDocumentEncoder();

  static const int maxDimension = 8192;
  static const int maxPixelCount = 32 * 1024 * 1024;

  @override
  Future<Uint8List> encode(Artboard artboard, {double scale = 1}) async {
    if (!scale.isFinite || scale <= 0) {
      throw ArgumentError.value(scale, 'scale', 'must be finite and positive');
    }
    final width = (artboard.size.width * scale).round();
    final height = (artboard.size.height * scale).round();
    if (width <= 0 || height <= 0) {
      throw StateError('The artboard must have a positive export size');
    }
    if (width > maxDimension ||
        height > maxDimension ||
        width * height > maxPixelCount) {
      throw StateError('PNG export exceeds the supported pixel budget');
    }

    final glass = artboardHasGlass(artboard);
    // Re-evaluate vectors at twice the requested size, then downsample. The
    // admission budget applies to internal buffers too, never only the output.
    final quality = glass ? 2 : 1;
    if (width * quality > maxDimension ||
        height * quality > maxDimension ||
        width * height * quality * quality > maxPixelCount) {
      throw StateError(
        'El cristal supera el tamaño PNG admitido. Reduce la escala.',
      );
    }
    if (glass) await ensureDocumentGlassProgram();
    final renderer = glass ? DocumentGlassRenderer(exporting: true) : null;
    final imageCache = DocumentImageCache(maximumPreviewDimension: 8192);
    final recorder = ui.PictureRecorder();
    ui.Picture? picture;
    ui.Image? image;
    ui.Image? reduced;
    try {
      await imageCache.prepareArtboard(artboard);
      final canvas = ui.Canvas(recorder)..scale(scale * quality);
      paintArtboardContent(
        canvas,
        artboard,
        glassRenderer: renderer,
        imageCache: imageCache,
        demand: scale * quality,
      );
      picture = recorder.endRecording();
      image = await picture.toImage(width * quality, height * quality);
      if (quality > 1) {
        final downsample = ui.PictureRecorder();
        ui.Canvas(downsample).drawImageRect(
          image,
          ui.Rect.fromLTWH(
            0,
            0,
            image.width.toDouble(),
            image.height.toDouble(),
          ),
          ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          ui.Paint()..filterQuality = ui.FilterQuality.low,
        );
        final downPicture = downsample.endRecording();
        try {
          reduced = await downPicture.toImage(width, height);
        } finally {
          downPicture.dispose();
        }
      }
      final data = await (reduced ?? image).toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data == null) {
        throw StateError('Flutter could not encode the PNG image');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      if (recorder.isRecording) recorder.endRecording().dispose();
      reduced?.dispose();
      image?.dispose();
      picture?.dispose();
      renderer?.dispose();
      imageCache.dispose();
    }
  }
}
