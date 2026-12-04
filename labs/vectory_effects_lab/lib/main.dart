import 'package:flutter/material.dart';

import 'lab_assets.dart';
import 'effects_lab_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeLabAssets();
  runApp(const EffectsLabApp());
}
