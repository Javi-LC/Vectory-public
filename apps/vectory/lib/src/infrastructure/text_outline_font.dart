import 'package:flutter/services.dart';

import '../core/model/text_outline.dart';

Future<void>? _loading;
Future<void> ensureTextOutlineFont() {
  if (textOutlineFontReady) return Future.value();
  return _loading ??= _load();
}

Future<void> _load() async {
  try {
    final bytes = await rootBundle.load('assets/fonts/InterTextBold.ttf');
    initializeTextOutlineFont(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
  } finally {
    _loading = null;
  }
}
