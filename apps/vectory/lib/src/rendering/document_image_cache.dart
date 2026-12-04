import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../core/model/vectory_document.dart';

/// Bounded decoded images shared by live painting and document export.
final class DocumentImageCache {
  DocumentImageCache({
    this.maximumDecodedBytes = 128 * 1024 * 1024,
    this.maximumPreviewDimension = 2048,
  });

  static const maximumDimension = 8192;
  static const maximumPixels = 16 * 1024 * 1024;

  final int maximumDecodedBytes;
  final int maximumPreviewDimension;
  final LinkedHashMap<ImageTexture, ui.Image> _images =
      LinkedHashMap<ImageTexture, ui.Image>();
  final Map<ImageTexture, Future<void>> _pending = {};
  final Map<ImageTexture, Size2> _sourceSizes = {};
  int _decodedBytes = 0;
  bool _disposed = false;
  Set<ImageTexture>? _wanted;

  ui.Image? imageFor(ImageTexture texture) {
    final image = _images.remove(texture);
    if (image != null) _images[texture] = image;
    return image;
  }

  /// Intrinsic dimensions are kept even when the viewport uses a smaller
  /// decoded preview, so numeric texture scale stays stable in PNG export.
  Size2? sourceSizeFor(ImageTexture texture) => _sourceSizes[texture];

  Future<void> prepareArtboard(Artboard artboard) async {
    final textures = <ImageTexture>{};
    void collect(DocumentNode node) {
      if (!node.visible) return;
      if (node case ImageNode(:final image)) textures.add(image);
      for (final layer in textureLayersOf(node)) {
        textures.add(layer.texture);
      }
      for (final border in bordersOf(node)) {
        if (border.texture case final texture?) textures.add(texture);
        for (final layer in border.textureLayers) {
          textures.add(layer.texture);
        }
      }
      if (node case GroupNode(:final children)) {
        for (final child in children) {
          collect(child);
        }
      }
    }

    for (final node in artboard.nodes) {
      collect(node);
    }
    _wanted = textures;
    for (final texture in _images.keys.toList()) {
      if (!textures.contains(texture)) {
        final image = _images.remove(texture)!;
        _sourceSizes.remove(texture);
        _decodedBytes -= image.width * image.height * 4;
        image.dispose();
      }
    }
    for (final texture in textures) {
      await prepare(texture);
    }
    final decodedBytes = textures.fold<int>(0, (total, texture) {
      final image = _images[texture];
      return total + (image == null ? 0 : image.width * image.height * 4);
    });
    if (decodedBytes > maximumDecodedBytes ||
        textures.any((texture) => !_images.containsKey(texture))) {
      throw const FormatException(
        'Las imágenes de este documento superan el límite de memoria. Reduce su resolución.',
      );
    }
  }

  Future<void> prepare(ImageTexture texture) {
    if (_disposed || _images.containsKey(texture)) return Future.value();
    return _pending.putIfAbsent(texture, () async {
      ui.Codec? codec;
      ui.ImmutableBuffer? buffer;
      ui.ImageDescriptor? descriptor;
      ui.FrameInfo? frame;
      try {
        buffer = await ui.ImmutableBuffer.fromUint8List(texture.bytes);
        descriptor = await ui.ImageDescriptor.encoded(buffer);
        if (descriptor.width > maximumDimension ||
            descriptor.height > maximumDimension ||
            descriptor.width * descriptor.height > maximumPixels) {
          throw const FormatException(
            'Una imagen del proyecto supera el límite de dimensiones.',
          );
        }
        if (descriptor.width > maximumDimension ||
            descriptor.height > maximumDimension ||
            descriptor.width * descriptor.height > maximumPixels) {
          throw const FormatException('Image exceeds the source size limit');
        }
        final longestSide = math.max(descriptor.width, descriptor.height);
        final scale = math.min(1.0, maximumPreviewDimension / longestSide);
        codec = await descriptor.instantiateCodec(
          targetWidth: (descriptor.width * scale).round().clamp(
            1,
            maximumDimension,
          ),
          targetHeight: (descriptor.height * scale).round().clamp(
            1,
            maximumDimension,
          ),
        );
        frame = await codec.getNextFrame();
        final image = frame.image;
        _sourceSizes[texture] = Size2(
          descriptor.width.toDouble(),
          descriptor.height.toDouble(),
        );
        final decodedBytes = image.width * image.height * 4;
        if (image.width > maximumDimension ||
            image.height > maximumDimension ||
            image.width * image.height > maximumPixels ||
            decodedBytes > maximumDecodedBytes) {
          image.dispose();
          throw const FormatException('Image exceeds the decoded size limit');
        }
        if (_decodedBytes + decodedBytes > maximumDecodedBytes) {
          image.dispose();
          throw const FormatException(
            'Las imágenes del proyecto superan el límite de memoria. Reduce su resolución o cierra otro proyecto.',
          );
        }
        if (_disposed || (_wanted != null && !_wanted!.contains(texture))) {
          image.dispose();
          return;
        }
        _images[texture] = image;
        _decodedBytes += decodedBytes;
      } catch (error) {
        if (error is FormatException) rethrow;
        throw FormatException('No se pudo decodificar la imagen: $error');
      } finally {
        codec?.dispose();
        descriptor?.dispose();
        buffer?.dispose();
        _pending.remove(texture);
      }
    });
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _sourceSizes.clear();
    _pending.clear();
    _wanted = null;
    _decodedBytes = 0;
  }
}
