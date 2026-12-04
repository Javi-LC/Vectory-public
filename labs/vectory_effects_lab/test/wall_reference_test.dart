import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory_effects_lab/lab_controller.dart';
import 'package:vectory_effects_lab/lab_renderer.dart';
import 'package:vectory_effects_lab/lab_scenes.dart';

void main() {
  test('white card reference has subtle sides and a long lower penumbra', () async {
    final controller = EffectsLabController();
    final renderer = EffectsSceneRenderer();
    addTearDown(controller.dispose);
    addTearDown(renderer.dispose);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(Colors.white, BlendMode.src);
    // Same framing as the supplied 1024x768 reference. The Lab's 960x640
    // scene remains centred, with room around the entire effect.
    canvas.translate(32, 64);
    renderer.paint(
      canvas,
      labScenes[LabScene.wallReference]!,
      controller,
      LabBackground.white,
      checker: false,
    );
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = await picture.toImage(1024, 768);
    addTearDown(image.dispose);
    final raw = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    double darkness(int x, int y) => 255.0 - raw.getUint8((y * 1024 + x) * 4);
    final profile = {
      'top': darkness(512, 225),
      'left': darkness(354, 384),
      'right': darkness(670, 384),
      'bottom': darkness(512, 542),
      'tail40': darkness(512, 575),
      'tail80': darkness(512, 615),
      'tail120': darkness(512, 655),
    };
    final folder = Directory(
      'build/shadow-evidence/wall-reference-${DateTime.now().millisecondsSinceEpoch}',
    );
    await folder.create(recursive: true);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await File('${folder.path}/wall-reference.png')
        .writeAsBytes(png.buffer.asUint8List());
    await File('${folder.path}/profile.txt').writeAsString('$profile\n');
    // ignore: avoid_print
    print('WALL_REFERENCE=${folder.absolute.path}\n$profile');
    expect(
      darkness(512, 384),
      0,
      reason: 'The white editable source remains white.',
    );
    expect(profile['left'], closeTo(profile['right']!, 2));
    expect(profile['left'], inInclusiveRange(5, 18));
    expect(profile['top'], lessThan(5));
    expect(profile['bottom'], greaterThan(profile['left']! * 3));
    expect(profile['bottom'], inInclusiveRange(40, 65));
    expect(profile['tail40'], inInclusiveRange(12, 28));
    expect(profile['tail80'], inInclusiveRange(2, 9));
    expect(profile['tail40'], greaterThan(profile['tail80']!));
    expect(profile['tail120'], lessThan(3));
  });
}
