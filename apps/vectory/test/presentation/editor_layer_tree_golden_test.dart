import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/presentation/editor_sidebar.dart';
import 'package:vectory/src/presentation/vectory_app.dart';

void main() {
  testWidgets('approved layer tree appearance', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Real bundled fonts: the default Ahem test font cannot validate fidelity.
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/InterVariable.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    final sample = VectoryDocument.sample();
    final controller = EditorController(
      initialDocument: VectoryDocument(
        id: 'golden',
        revision: 0,
        artboards: [
          Artboard(
            id: 'board',
            name: 'Capas',
            size: const Size2(800, 600),
            background: const ArgbColor(0xffffffff),
            nodes: [
              GroupNode(
                id: 'outer',
                name: 'Artwork',
                children: [
                  GroupNode(
                    id: 'inner',
                    name: 'Details',
                    children: [sample.nodeById('shape-1')!],
                  ),
                  sample.nodeById('text-1')!,
                ],
              ),
              const RectangleNode(
                id: 'hidden',
                name: 'Rectangle',
                position: Vec2(0, 0),
                size: Size2(10, 10),
                fill: ArgbColor(0xffffffff),
                visible: false,
                locked: true,
              ),
            ],
          ),
        ],
      ),
    )..selectNode('shape-1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(VectoryApp(controller: controller));
    final appTheme = Theme.of(tester.element(find.byType(EditorSidebar)));
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          scrollbars: false,
        ),
        home: Center(
          child: RepaintBoundary(
            key: const Key('layer-tree-golden'),
            child: SizedBox(
              width: 288,
              height: 430,
              child: EditorSidebar(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(const Key('layer-tree-golden')),
      matchesGoldenFile('goldens/layer-tree.png'),
    );
  });
}
