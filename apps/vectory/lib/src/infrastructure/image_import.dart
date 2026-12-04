import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:pasteboard/pasteboard.dart';

import '../core/model/vectory_document.dart';

const _maxBytes = ImageTexture.maximumBytes;
const _maxPixels = 16 * 1024 * 1024;
const _imageTypes = XTypeGroup(
  label: 'Imágenes',
  extensions: ['png', 'jpg', 'jpeg', 'webp'],
  mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
);

typedef ImportedImage = ({ImageTexture texture, Size2 size, String name});

Future<List<XFile>> pickImageFiles() =>
    openFiles(acceptedTypeGroups: [_imageTypes]);

Future<XFile?> pickTextureFile() => openFile(acceptedTypeGroups: [_imageTypes]);

Future<ImportedImage> readImageFile(XFile file) async {
  if (await file.length() > _maxBytes) throw _imageTooLarge;
  final data = BytesBuilder(copy: false);
  await for (final chunk in file.openRead()) {
    if (data.length + chunk.length > _maxBytes) throw _imageTooLarge;
    data.add(chunk);
  }
  return _decodeImage(data.takeBytes(), file.name);
}

Future<ImportedImage?> readClipboardImage() async {
  final nativeBytes = Platform.isAndroid || Platform.isWindows
      ? await const MethodChannel('vectory/image_clipboard')
            .invokeMethod<Uint8List>('read', _maxBytes)
      : null;
  final bytes =
      nativeBytes ?? (Platform.isAndroid ? null : await Pasteboard.image);
  if (bytes != null) return _decodeImage(bytes, 'Imagen pegada');
  if (Platform.isWindows) {
    final files = await Pasteboard.files();
    for (final path in files) {
      if (RegExp(r'\.(png|jpe?g|webp)$', caseSensitive: false).hasMatch(path)) {
        return readImageFile(XFile(path));
      }
    }
  }
  return null;
}

const _imageTooLarge = FormatException('La imagen supera el límite de 12 MB.');

Future<ImportedImage> _decodeImage(Uint8List bytes, String name) async {
  if (bytes.length > _maxBytes) throw _imageTooLarge;
  final mime = switch (bytes) {
    [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...] => 'image/png',
    [0xff, 0xd8, 0xff, ...] => 'image/jpeg',
    [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] =>
      'image/webp',
    _ => throw const FormatException('Selecciona una imagen PNG, JPEG o WebP.'),
  };
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final width = descriptor.width;
    final height = descriptor.height;
    if (width <= 0 ||
        height <= 0 ||
        width > 8192 ||
        height > 8192 ||
        width * height > _maxPixels) {
      throw const FormatException('La imagen supera el límite de dimensiones.');
    }
    codec = await descriptor.instantiateCodec(targetWidth: 1, targetHeight: 1);
    final frame = await codec.getNextFrame();
    frame.image.dispose();
    return (
      texture: ImageTexture.fromBytes(bytes, mimeType: mime),
      size: Size2(width.toDouble(), height.toDouble()),
      name: name,
    );
  } on StateError {
    throw const FormatException('La imagen está dañada o no se puede abrir.');
  } finally {
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }
}
