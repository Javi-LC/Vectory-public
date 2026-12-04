import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/infrastructure/image_import.dart';
import 'package:vectory/src/presentation/editor_color_picker.dart';
import 'package:vectory/src/presentation/editor_panel_controls.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

Future<Uint8List> _png() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(Colors.orange, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(4, 2);
  picture.dispose();
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
  }
}

void main() {
  test('image bytes are validated, embedded and sized on import', () async {
    final bytes = await _png();
    final read = await readImageFile(XFile.fromData(bytes, path: 'foto.png'));
    expect(read.size, const Size2(4, 2));
    expect(read.texture.mimeType, 'image/png');
    final controller = EditorController();
    addTearDown(controller.dispose);
    controller.addImage(read.texture, read.size, read.name);
    final image = controller.selectedNode! as ImageNode;
    expect(image.name, 'foto.png');
    expect(image.image.bytes, bytes);
    controller.undo();
    expect(controller.document.nodeById(image.id), isNull);
    await expectLater(
      readImageFile(XFile.fromData(Uint8List.fromList([1, 2, 3]))),
      throwsFormatException,
    );
  });

  testWidgets('numeric field consumes the wheel only when focused', (
    tester,
  ) async {
    final values = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EditorValueField(
            label: 'Ancho',
            value: '10',
            keyboardType: TextInputType.number,
            onCommit: (value) {
              values.add(value);
              return true;
            },
          ),
        ),
      ),
    );
    final field = find.byType(TextField);
    void wheel(double delta) {
      tester.binding.handlePointerEvent(
        PointerScrollEvent(
          kind: PointerDeviceKind.mouse,
          position: tester.getCenter(field),
          scrollDelta: Offset(0, delta),
        ),
      );
    }

    wheel(-100);
    await tester.pump();
    expect(values, isEmpty);
    await tester.tap(field);
    await tester.pump();
    wheel(-100);
    await tester.pump();
    wheel(100);
    await tester.pump();
    expect(values, ['11', '10']);
  });

  testWidgets('Ctrl-click selects layers and groups them with one undo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = EditorController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    await tester.pumpAndSettle();
    final nodes = controller.document.activeArtboard.nodes;
    final first = nodes.first;
    final second = nodes[1];
    await tester.tap(find.byKey(Key('layer-${first.id}')));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.byKey(Key('layer-${second.id}')));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(controller.selectedNodeIds, {first.id, second.id});
    await tester.tap(find.byKey(const Key('group-selected-layers-button')));
    await tester.pumpAndSettle();
    final group = controller.selectedNode! as GroupNode;
    expect(group.children, [first, second]);
    controller.undo();
    expect(controller.document.activeArtboard.nodes, nodes);
  });

  testWidgets('the texture tab publishes an image and can return to solid', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final texture = ImageTexture.fromBytes(
      (await tester.runAsync(_png))!,
      mimeType: 'image/png',
    );
    ImageTexture? activeTexture;
    List<ImageTextureLayer> activeLayers = const [];
    ArgbColor? activeBaseColor;
    var includeBase = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 700,
            child: EditorColorPicker(
              initialColor: Colors.orange,
              onChanged: (_) {},
              onApply: (_) {},
              onCancel: () {},
              loadTexture: ({required paste}) async => texture,
              onTextureLayersChanged: (value, color, includeBaseColor) {
                activeLayers = value;
                activeTexture = value.isEmpty ? null : value.first.texture;
                activeBaseColor = color;
                includeBase = includeBaseColor;
              },
              onFillChanged: (_) => activeTexture = null,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('color-mode-image')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('texture-open-file')));
    await tester.pump();
    expect(activeTexture, texture);
    expect(find.text('Rellenar'), findsOneWidget);
    expect(find.text('Mosaico'), findsOneWidget);
    await tester.tap(find.text('Mosaico'));
    await tester.pump();
    expect(find.text('Ajustar'), findsOneWidget);
    expect(find.text('Escala'), findsWidgets);
    final numericScale = find.widgetWithText(
      SegmentedButton<TextureScaleMode>,
      'Escala',
    );
    await tester.ensureVisible(numericScale);
    await tester.tap(numericScale);
    await tester.pump();
    await tester.enterText(find.byKey(const Key('texture-scale-0')), '250');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(activeLayers.single.mode, TextureFillMode.tile);
    expect(activeLayers.single.scaleMode, TextureScaleMode.numeric);
    expect(activeLayers.single.scale, 2.5);
    final baseSwitch = find.text('Color bajo la textura');
    await tester.ensureVisible(baseSwitch);
    await tester.tap(baseSwitch);
    await tester.pumpAndSettle();
    expect(includeBase, isTrue);
    await tester.tap(find.byKey(const Key('color-mode-solid')));
    await tester.pumpAndSettle();
    expect(activeTexture, isNull);
    final hex = find.byKey(const ValueKey('color-value-hex'));
    await tester.ensureVisible(hex);
    await tester.enterText(hex, '336699');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final imageMode = find.byKey(const Key('color-mode-image'));
    await tester.ensureVisible(imageMode);
    await tester.tap(imageMode);
    await tester.pumpAndSettle();
    expect(activeLayers.single.scale, 2.5);
    expect(activeBaseColor, const ArgbColor(0xff336699));
    expect(includeBase, isTrue);
  });
}
