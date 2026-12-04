import 'package:flutter/foundation.dart';

import '../core/model/vectory_document.dart';
import 'editor_controller.dart';
import 'document_autosave.dart';
import 'workspace_home_controller.dart';

/// Real document sessions. Switching a tab never copies/replaces the active
/// document: selection, history, pending save and camera ownership stay local.
final class EditorWorkspace extends ChangeNotifier {
  EditorWorkspace(EditorController initial, {this.ownsInitial = false}) {
    _documents.add(initial);
    _tabs.add(initial);
    _active = initial;
    home = WorkspaceHomeController(this, store: initial.workspaceCatalogStore);
    home.addListener(notifyListeners);
    _listen(initial);
    ready = loadProjects();
  }

  final bool ownsInitial;
  late final WorkspaceHomeController home;
  late final Future<void> ready;
  final List<EditorController> _documents = [];
  final List<EditorController> _tabs = [];
  final Map<EditorController, VoidCallback> _documentListeners = {};
  final Map<EditorController, DocumentAutosave> _autosaves = {};
  EditorController? _active;
  int _sequence = 0;
  bool _disposed = false;
  bool _recoveriesPaused = false;
  String? catalogError;

  Future<void> loadProjects() async {
    await home.load();
    if (_disposed) return;
    try {
      final projects = await _documents.first.loadWorkspaceProjects();
      if (_disposed) {
        for (final project in projects) {
          project.dispose();
        }
        return;
      }
      final ids = _documents
          .map((controller) => controller.document.id)
          .toSet();
      for (final project in projects) {
        if (!ids.add(project.document.id)) {
          project.dispose();
          continue;
        }
        _documents.add(project);
        _listen(project);
      }
      home.synchronize();
      if (projects.isNotEmpty) notifyListeners();
    } on Object catch (error) {
      if (!_disposed) {
        catalogError = 'No se pudieron leer los proyectos guardados: $error';
        notifyListeners();
      }
    }
  }

  List<EditorController> get documents => List.unmodifiable(_documents);
  List<EditorController> get tabs => List.unmodifiable(_tabs);
  EditorController? get active => _active;
  bool get isHome => _active == null;

  void _listen(EditorController controller, {bool saveInitial = false}) {
    void listener() {
      home.synchronize(changedDocument: controller);
      notifyListeners();
    }

    _documentListeners[controller] = listener;
    controller.addListener(listener);
    _autosaves[controller] = DocumentAutosave(
      controller,
      saveInitial: saveInitial,
    );
    if (_recoveriesPaused) _autosaves[controller]!.pause();
  }

  Future<bool> flushRecoveries() async {
    var success = true;
    for (final autosave in _autosaves.values.toList()) {
      if (!autosave.controller.recoveryAvailable) continue;
      if (!await autosave.flush()) success = false;
    }
    return success;
  }

  Future<bool> retryRecovery(EditorController controller) async =>
      await _autosaves[controller]?.flush() ?? false;

  Future<void> pauseRecoveries() async {
    _recoveriesPaused = true;
    for (final autosave in _autosaves.values.toList()) {
      await autosave.pause();
    }
  }

  void resumeRecoveries() {
    _recoveriesPaused = false;
    for (final autosave in _autosaves.values) {
      autosave.resume();
    }
  }

  void showHome() {
    _active?.cancelDrag();
    _active = null;
    notifyListeners();
  }

  void activate(EditorController document) {
    if (!_documents.contains(document)) {
      throw StateError('Unknown workspace document');
    }
    _active?.cancelDrag();
    if (!_tabs.contains(document)) _tabs.add(document);
    _active = document;
    notifyListeners();
  }

  EditorController createDocument({
    String? name,
    Size2 size = const Size2(1000, 700),
  }) {
    final sequence = ++_sequence;
    final id = 'project-${DateTime.now().microsecondsSinceEpoch}-$sequence';
    final controller = _documents.first.createSibling(
      VectoryDocument(
        id: id,
        revision: 0,
        artboards: [
          Artboard(
            id: '$id-artboard',
            name: name?.trim().isNotEmpty == true
                ? name!.trim()
                : 'Proyecto $sequence',
            size: size,
            background: const ArgbColor(0xfff7f8fc),
            nodes: const [],
          ),
        ],
      ),
    );
    _documents.add(controller);
    _listen(controller, saveInitial: true);
    home.registerNewProject(controller);
    activate(controller);
    return controller;
  }

  EditorController duplicate(EditorController source) {
    final id =
        'project-${DateTime.now().microsecondsSinceEpoch}-${++_sequence}';
    final document = source.document;
    final controller = source.createSibling(
      VectoryDocument(
        id: id,
        revision: 0,
        artboards: [
          for (final artboard in document.artboards)
            Artboard(
              id: artboard.id,
              name: '${artboard.name} copia',
              size: artboard.size,
              background: artboard.background,
              nodes: artboard.nodes,
            ),
        ],
      ),
    );
    _documents.add(controller);
    _listen(controller, saveInitial: true);
    home.registerNewProject(controller);
    activate(controller);
    return controller;
  }

  /// Caller must resolve dirty-state confirmation first. Closing a tab does
  /// not delete a project; Home may reopen the session, including unsaved work.
  bool closeTab(EditorController controller) {
    if (controller.isBusy || controller.isDragging) return false;
    final index = _tabs.indexOf(controller);
    if (index < 0) return false;
    _tabs.removeAt(index);
    if (_active == controller) {
      _active = _tabs.isEmpty ? null : _tabs[index.clamp(0, _tabs.length - 1)];
    }
    notifyListeners();
    return true;
  }

  EditorController importDocument(VectoryDocument source) {
    final id =
        'project-${DateTime.now().microsecondsSinceEpoch}-${++_sequence}';
    final controller = _documents.first.createSibling(
      VectoryDocument(id: id, revision: 0, artboards: source.artboards),
    );
    _documents.add(controller);
    _listen(controller, saveInitial: true);
    home.registerNewProject(controller);
    activate(controller);
    return controller;
  }

  @override
  void dispose() {
    _disposed = true;
    home.removeListener(notifyListeners);
    home.dispose();
    for (final autosave in _autosaves.values) {
      autosave.dispose();
    }
    for (var i = 0; i < _documents.length; i++) {
      _documents[i].removeListener(_documentListeners[_documents[i]]!);
      if (i > 0 || ownsInitial) _documents[i].dispose();
    }
    super.dispose();
  }
}
