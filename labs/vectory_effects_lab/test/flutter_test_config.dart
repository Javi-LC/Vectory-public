import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:vectory_effects_lab/lab_assets.dart';

Future<void> testExecutable(FutureOr<void> Function() main) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeLabAssets();
  await main();
}
