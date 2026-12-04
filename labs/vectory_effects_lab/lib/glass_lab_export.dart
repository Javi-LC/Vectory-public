import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:vectory/vectory_effects_lab.dart';

import 'glass_lab_renderer.dart';

enum GlassPngSize {
  standard(960, 640),
  large(1920, 1280);

  const GlassPngSize(this.width, this.height);
  final int width, height;
  String get label => '$width × $height';
}

/// Immutable scene captured at the export click, independent of camera/edits.
final class GlassExportScene {
  const GlassExportScene({
    required this.material,
    this.background = GlassBackground.colors,
    this.shape = GlassShape.card,
    this.text = 'GLASS',
    this.position = ui.Offset.zero,
    this.enabled = true,
    this.movement = 0,
    this.light = const ui.Offset(-.5, -.866),
  });
  final GlassMaterial material;
  final GlassBackground background;
  final GlassShape shape;
  final String text;
  final ui.Offset position, light;
  final bool enabled;
  final double movement;
}

/// Rasterizes vectors and optical derivatives at twice the output resolution,
/// then averages subpixels. Never enlarges an existing viewport capture.
Future<Uint8List> renderGlassPng(
  ui.FragmentProgram program,
  GlassExportScene scene, {
  GlassPngSize size = GlassPngSize.standard,
}) async {
  final scale = 2.0 * size.width / 960;
  final renderer = GlassLabRenderer(
    program,
    exporting: true,
    surfaceScale: scale,
  );
  ui.Picture? scenePicture, outputPicture;
  ui.Image? supersampled, output;
  try {
    final recorder = ui.PictureRecorder();
    try {
      renderer.paint(
        ui.Canvas(recorder)..scale(scale),
        material: scene.material,
        background: scene.background,
        shape: scene.shape,
        text: scene.text,
        position: scene.position,
        enabled: scene.enabled,
        movement: scene.movement,
        light: scene.light,
        scale: scale,
        strict: true,
      );
    } finally {
      scenePicture = recorder.endRecording();
    }
    supersampled = await scenePicture.toImage(size.width * 2, size.height * 2);
    final recorderOut = ui.PictureRecorder();
    ui.Canvas(recorderOut).drawImageRect(
      supersampled,
      ui.Rect.fromLTWH(0, 0, size.width * 2.0, size.height * 2.0),
      ui.Rect.fromLTWH(0, 0, size.width.toDouble(), size.height.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.low,
    );
    outputPicture = recorderOut.endRecording();
    output = await outputPicture.toImage(size.width, size.height);
    final data = await output.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('No se pudo codificar el PNG.');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    output?.dispose();
    supersampled?.dispose();
    outputPicture?.dispose();
    scenePicture?.dispose();
    renderer.dispose();
  }
}
