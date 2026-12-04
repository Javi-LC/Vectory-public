import 'dart:typed_data';

/// Encoded image bytes stored inside a document so projects remain portable.
final class ImageTexture {
  ImageTexture.fromBytes(Uint8List bytes, {required this.mimeType})
    : bytes = Uint8List.fromList(bytes).asUnmodifiableView() {
    if (!supportedMimeTypes.contains(mimeType)) {
      throw ArgumentError.value(mimeType, 'mimeType', 'Unsupported image type');
    }
    if (bytes.isEmpty || bytes.length > maximumBytes) {
      throw ArgumentError.value(
        bytes.length,
        'bytes',
        'Image must be 1..$maximumBytes bytes',
      );
    }
  }

  static const maximumBytes = 12 * 1024 * 1024;
  static const maximumDocumentResourceBytes = 32 * 1024 * 1024;
  static const supportedMimeTypes = {'image/png', 'image/jpeg', 'image/webp'};

  final Uint8List bytes;
  final String mimeType;

  @override
  bool operator ==(Object other) =>
      other is ImageTexture &&
      other.mimeType == mimeType &&
      _bytesEqual(other.bytes, bytes);

  @override
  late final int hashCode = Object.hash(mimeType, Object.hashAll(bytes));
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}
