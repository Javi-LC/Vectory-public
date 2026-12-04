import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/presentation/editor_menu.dart';

void main() {
  testWidgets(
    'standard menus scroll enlarged labels at the window edge and dismiss',
    (tester) async {
      tester.view.physicalSize = const Size(320, 260);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int? selected;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomRight,
              child: EditorMenuButton<int>(
                key: const Key('open-menu'),
                onSelected: (value) => selected = value,
                itemBuilder: (_) => [
                  for (var i = 0; i < 8; i++)
                    EditorMenuItem<int>(
                      key: ValueKey('menu-item-$i'),
                      value: i,
                      child: Text(
                        'Elemento $i con una etiqueta larga que necesita varias líneas',
                      ),
                    ),
                ],
                child: const SizedBox(
                  width: 100,
                  height: 44,
                  child: Center(child: Text('Menú')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-menu')));
      await tester.pumpAndSettle();
      final last = find.byKey(const Key('menu-item-7'));
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      final rect = tester.getRect(last);
      expect(rect.right, lessThanOrEqualTo(312));
      expect(rect.bottom, lessThanOrEqualTo(252));
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(selected, 7);
      expect(last, findsNothing);
      await tester.tap(find.byKey(const Key('open-menu')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(1, 1));
      await tester.pumpAndSettle();
      expect(last, findsNothing);
      expect(selected, 7);
      expect(tester.takeException(), isNull);
    },
  );
}
