import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/library/fill_library.dart';
import 'package:vectory/src/core/model/vectory_document.dart';
import 'package:vectory/src/application/fill_library_controller.dart';
import 'package:vectory/src/application/editor_controller.dart';
import 'package:vectory/src/infrastructure/persistence/fill_library_store.dart';

void main() {
  SavedFill gradient(GradientKind kind) => SavedFill(
    const ArgbColor(0x40ffffff),
    FillGradient(
      kind: kind,
      angle: 1.2,
      center: const Vec2(.3, .7),
      radius: .8,
      stops: const [
        GradientStop(0, ArgbColor(0x80ff0000)),
        GradientStop(.3, ArgbColor(0x6000ff00)),
        GradientStop(1, ArgbColor(0xff0000ff)),
      ],
    ),
  );
  test('empty library has no demo colors; snapshots are immutable and all fills round-trip', () {
    expect(FillLibrary.empty().folders.single.fills, isEmpty);
    final fills = [
      const SavedFill(ArgbColor(0x80123456)),
      for (final kind in GradientKind.values) gradient(kind),
    ];
    final library = FillLibrary(
      revision: 3,
      nextId: 2,
      folders: [FillFolder(id: 'folder-1', name: 'Marca', fills: fills)],
      recents: fills,
    );
    fills.clear();
    final restored = FillLibrary.decode(library.encode());
    expect(restored.encode(), library.encode());
    expect(restored.folders.single.fills.length, 4);
    expect(() => restored.folders.clear(), throwsUnsupportedError);
  });
  test('codec rejects unsupported and invalid library state', () {
    final root =
        jsonDecode(FillLibrary.empty().encode()) as Map<String, dynamic>;
    root['formatVersion'] = 2;
    expect(() => FillLibrary.decode(jsonEncode(root)), throwsFormatException);
    root['formatVersion'] = 1;
    root['folders'] = [];
    expect(() => FillLibrary.decode(jsonEncode(root)), throwsFormatException);
    expect(() => SavedFill.fromJson({'color': -1}), throwsFormatException);
    final fill = gradient(GradientKind.linear).toJson();
    final g = fill['gradient'] as Map<String, Object?>;
    g['radius'] = 0;
    expect(() => SavedFill.fromJson(fill), throwsFormatException);
  });
  test('library mutations and recents have their own undo, revisions and persistence', () async {
    final store = _Store();
    final controller = FillLibraryController(store: store);
    await controller.initialize();
    addTearDown(controller.dispose);
    final document = EditorController()..selectNode('shape-1');
    addTearDown(document.dispose);
    final original = document.document;
    controller.replace(
      nextId: 2,
      folders: [
        FillFolder(
          id: 'folder-1',
          name: 'Marca',
          fills: [gradient(GradientKind.angular)],
        ),
      ],
      recents: [],
    );
    controller.remember(gradient(GradientKind.angular));
    expect(document.document, same(original));
    expect(document.canUndo, isFalse);
    expect(await controller.flush(), isTrue);
    final reopened = FillLibraryController(store: store);
    await reopened.initialize();
    addTearDown(reopened.dispose);
    expect(
      reopened.library.folders.single.fills.single,
      gradient(GradientKind.angular),
    );
    document.beginColorEdit();
    final fill = reopened.library.folders.single.fills.single;
    document.previewFill(fill.color, fill.gradient);
    document.endColorEdit();
    expect(savedFillOf(document.selectedNode), fill);
    document.undo();
    expect(document.selectedNode, original.nodeById('shape-1'));
    controller.undo();
    expect(controller.library.folders.single.name, 'Mis colores');
    expect(controller.library.revision, greaterThan(store.value!.revision));
  });
  test('failed load blocks writes; failed save retains changes and retry serializes latest snapshot', () async {
    final store = _Store()..failLoad = true;
    final controller = FillLibraryController(store: store);
    addTearDown(controller.dispose);
    await controller.initialize();
    expect(controller.ready, isFalse);
    expect(
      controller.replace(
        nextId: 1,
        folders: FillLibrary.empty().folders,
        recents: [],
      ),
      isFalse,
    );
    expect(store.writes, 0);
    store.failLoad = false;
    await controller.initialize();
    controller.remember(const SavedFill(ArgbColor(0xffff0000)));
    store.failSave = true;
    expect(await controller.flush(), isFalse);
    expect(controller.library.recents.single.color.value, 0xffff0000);
    store.failSave = false;
    controller.remember(const SavedFill(ArgbColor(0xff00ff00)));
    await Future.wait([controller.flush(), controller.flush()]);
    expect(store.value!.revision, controller.library.revision);
    expect(controller.error, isNull);
    expect(store.maxActive, 1);
  });
  test('atomic store recovers newest valid tmp or backup and preserves corrupt originals', () async {
    final directory = await Directory.systemTemp.createTemp(
      'vectory-library-test-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final store = AtomicFillLibraryStore(directory);
    expect(await store.load(), isNull);
    await store.save(FillLibrary.empty());
    final updated = FillLibrary(
      revision: 2,
      nextId: 1,
      folders: FillLibrary.empty().folders,
      recents: [gradient(GradientKind.radial)],
    );
    await store.save(updated);
    await store.file().writeAsString('{broken');
    expect((await store.load())!.revision, 0);
    await store.file('.tmp').writeAsString(updated.encode());
    expect((await store.load())!.recents.single, gradient(GradientKind.radial));
    await store.file('.tmp').delete();
    await store.file('.bak').writeAsString('{broken');
    await expectLater(store.load(), throwsFormatException);
    expect(await store.file().readAsString(), '{broken');
  });
}

class _Store implements FillLibraryStore {
  FillLibrary? value;
  bool failLoad = false, failSave = false;
  int writes = 0, active = 0, maxActive = 0;
  @override
  Future<FillLibrary?> load() async {
    if (failLoad) throw StateError('load');
    return value;
  }

  @override
  Future<void> save(FillLibrary library) async {
    active++;
    if (active > maxActive) maxActive = active;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (failSave) throw StateError('save');
      value = library;
      writes++;
    } finally {
      active--;
    }
  }
}
