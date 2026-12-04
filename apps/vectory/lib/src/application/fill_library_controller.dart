import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/library/fill_library.dart';

final class FillLibraryController extends ChangeNotifier {
  FillLibraryController({
    FillLibraryStore? store,
    Future<FillLibraryStore> Function()? createStore,
  }) : _store = store,
       _createStore = createStore,
       ready = store == null && createStore == null;
  FillLibraryStore? _store;
  final Future<FillLibraryStore> Function()? _createStore;
  FillLibrary library = FillLibrary.empty();
  bool ready;
  bool loading = false;
  bool saving = false;
  String? error;
  int _savedRevision = 0;
  final List<FillLibrary> _history = [];
  bool get canUndo => _history.isNotEmpty;
  bool _disposed = false;
  Timer? _timer;
  Future<void> _writes = Future.value();
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    if (ready || loading) return;
    loading = true;
    error = null;
    _notify();
    try {
      _store ??= await _createStore!();
      library = await _store!.load() ?? FillLibrary.empty();
      _savedRevision = library.revision;
      ready = true;
    } on Object {
      error = 'No se pudo abrir la biblioteca. Tus archivos se conservan.';
    }
    loading = false;
    _notify();
  }

  bool replace({
    required int nextId,
    required List<FillFolder> folders,
    required List<SavedFill> recents,
    bool recordHistory = true,
  }) {
    if (!ready) return false;
    try {
      final candidate = FillLibrary(
        revision: library.revision,
        nextId: nextId,
        folders: folders,
        recents: recents,
      );
      if (candidate.encode() == library.encode()) return true;
      if (recordHistory) {
        _history.add(library);
        if (_history.length > 20) _history.removeAt(0);
      }
      library = FillLibrary(
        revision: library.revision + 1,
        nextId: nextId,
        folders: folders,
        recents: recents,
      );
    } on ArgumentError {
      error = 'La biblioteca admite hasta 100 carpetas y 2048 rellenos.';
      _notify();
      return false;
    }
    error = null;
    _timer?.cancel();
    if (_store != null) {
      _timer = Timer(const Duration(milliseconds: 180), _queueSave);
    }
    _notify();
    return true;
  }

  void undo() {
    if (!ready || _history.isEmpty) return;
    final previous = _history.removeLast();
    replace(
      nextId: library.nextId,
      folders: previous.folders,
      recents: previous.recents,
      recordHistory: false,
    );
  }

  void remember(SavedFill fill) {
    if (!ready) return;
    replace(
      recordHistory: false,
      nextId: library.nextId,
      folders: library.folders,
      recents: [
        fill,
        ...library.recents.where((recent) => recent != fill),
      ].take(6).toList(),
    );
  }

  void _queueSave() {
    _writes = _writes.then((_) async {
      if (_store == null || _savedRevision == library.revision) return;
      final snapshot = library;
      saving = true;
      _notify();
      try {
        await _store!.save(snapshot);
        _savedRevision = snapshot.revision;
        error = null;
      } on Object {
        error = 'No se pudo guardar la biblioteca. Reintenta para conservar los cambios.';
      }
      saving = false;
      _notify();
    });
  }

  Future<bool> flush() async {
    _timer?.cancel();
    if (!ready) return false;
    _queueSave();
    await _writes;
    return error == null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (ready) unawaited(flush());
    _disposed = true;
    super.dispose();
  }
}
