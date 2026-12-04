import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/infrastructure/text_outline_font.dart';
import 'package:vectory/src/rendering/document_glass_renderer.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await ensureTextOutlineFont();
  await ensureDocumentGlassProgram();
  await testMain();
}
