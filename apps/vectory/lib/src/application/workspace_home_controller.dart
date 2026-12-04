import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/model/vectory_document.dart';
import '../core/persistence/document_codec.dart';
import '../core/workspace/workspace_catalog.dart';
import 'editor_controller.dart';
import 'editor_workspace.dart';

enum WorkspaceHomeSection { projects, templates, components, trash }

enum WorkspaceProjectSort { size, age, name }

/// Ephemeral navigation preferences, never document/history data.
final class WorkspaceHomeViewState {
  WorkspaceHomeSection section = WorkspaceHomeSection.projects;
  WorkspaceProjectSort sort = WorkspaceProjectSort.age;
  String? folderId;
  String query = '';
  Set<String> expandedFolders = {};
  bool showAll = true, listMode = false, ascending = false;
  bool foldersExpanded = true,
      projectsExpanded = true,
      allFoldersVisible = false;
  double recentOffset = 0, treeOffset = 0;
}

/// Read-only presentation data; previews always come from the real document.
final class HomeProject {
  const HomeProject(this.controller, this.metadata, this.now);
  final EditorController controller;
  final WorkspaceProject metadata;
  final DateTime now;
  String get id => controller.document.id;
  String get name => metadata.name ?? controller.document.activeArtboard.name;
  int get width => controller.document.activeArtboard.size.width.round();
  int get height => controller.document.activeArtboard.size.height.round();
  String? get folderId => metadata.folderId;
  DateTime? get modifiedAt => metadata.modifiedAt;
  String get lastEditedLabel => workspaceDateLabel(metadata.modifiedAt, now);
  String get createdLabel => workspaceDateLabel(metadata.createdAt, now);
  Artboard get artboard => controller.document.activeArtboard;
}

final class HomeFolder {
  const HomeFolder(this.metadata, this.now);
  final WorkspaceFolder metadata;
  final DateTime now;
  String get id => metadata.id;
  String get name => metadata.name;
  String? get parentId => metadata.parentId;
  String get createdLabel => workspaceDateLabel(metadata.createdAt, now);
}

String workspaceDateLabel(DateTime? value, DateTime now) {
  if (value == null) return 'fecha no disponible';
  final difference = now.difference(value);
  if (difference.inMinutes < 1) return 'hace un momento';
  if (difference.inHours < 1) return 'hace ${difference.inMinutes} min';
  if (difference.inDays < 1) return 'hace ${difference.inHours} h';
  if (difference.inDays == 1) return 'ayer';
  if (difference.inDays < 30) return 'hace ${difference.inDays} días';
  return '${value.toLocal().day.toString().padLeft(2, '0')}/${value.toLocal().month.toString().padLeft(2, '0')}/${value.toLocal().year}';
}

/// Catalog operations and persistence, independent of Home widget layout.
/// This is not a plugin runtime or a template/component creation engine.
final class WorkspaceHomeController extends ChangeNotifier {
  WorkspaceHomeController(
    this.workspace, {
    this.store,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;
  final EditorWorkspace workspace;
  final WorkspaceCatalogStore? store;
  final DateTime Function() clock;
  final viewState = WorkspaceHomeViewState();
  WorkspaceCatalog _catalog = WorkspaceCatalog();
  final Map<String, int> _revisions = {};
  Timer? _writeTimer;
  Future<void> _writeQueue = Future.value();
  bool _loaded = false, _disposed = false;
  bool _loadFailed = false;
  int _sequence = 0;
  String? persistenceError;
  WorkspaceCatalog get catalog => _catalog;
  List<HomeFolder> get folders => [
    for (final f in _catalog.folders)
      if (!isFolderTrashed(f.id)) HomeFolder(f, clock()),
  ];
  List<HomeFolder> get trashFolders => [
    for (final f in _catalog.folders)
      if (f.trashed) HomeFolder(f, clock()),
  ];
  List<HomeProject> get projects => [
    for (final c in workspace.documents)
      if (!isProjectTrashed(c.document.id)) projectFor(c),
  ];
  List<HomeProject> get trashedProjects => [
    for (final c in workspace.documents)
      if (isProjectTrashed(c.document.id)) projectFor(c),
  ];
  String projectName(EditorController controller) =>
      projectFor(controller).name;
  HomeProject projectFor(EditorController controller) => HomeProject(
    controller,
    _catalog.projects
            .where((p) => p.id == controller.document.id)
            .firstOrNull ??
        WorkspaceProject(id: controller.document.id),
    clock(),
  );
  bool isFolderTrashed(String? id) {
    final visited = <String>{};
    while (id != null && visited.add(id)) {
      final folder = _catalog.folders.where((f) => f.id == id).firstOrNull;
      if (folder == null) return false;
      if (folder.trashed) return true;
      id = folder.parentId;
    }
    return false;
  }

  bool isProjectTrashed(String id) {
    final record = _catalog.projects.where((p) => p.id == id).firstOrNull;
    return record != null &&
        (record.trashed || isFolderTrashed(record.folderId));
  }

  Future<void> load() async {
    _loadFailed = false;
    persistenceError = null;
    try {
      final loaded = await store?.loadWorkspaceCatalog();
      if (_disposed) return;
      if (loaded != null) {
        // In-session changes made while startup I/O was pending win conflicts.
        final folderIds = _catalog.folders.map((f) => f.id).toSet();
        final localProjects = _catalog.projects
            .where(
              (p) =>
                  p.name != null ||
                  p.folderId != null ||
                  p.createdAt != null ||
                  p.modifiedAt != null ||
                  p.trashed,
            )
            .toList();
        final projectIds = localProjects.map((p) => p.id).toSet();
        _catalog = WorkspaceCatalog(
          revision: loaded.revision + _catalog.revision,
          folders: [
            ...loaded.folders.where((f) => !folderIds.contains(f.id)),
            ..._catalog.folders,
          ],
          projects: [
            ...loaded.projects.where((p) => !projectIds.contains(p.id)),
            ...localProjects,
          ],
        );
      }
    } on Object catch (error) {
      _loadFailed = true;
      if (!_disposed) {
        persistenceError = 'No se pudo leer la organización: $error';
      }
    }
    if (_disposed) return;
    _loaded = true;
    synchronize();
    notifyListeners();
  }

  /// Called after document/session changes; gesture previews do not write I/O.
  void synchronize({EditorController? changedDocument}) {
    if (_disposed) return;
    // The gesture hot path does not scan, allocate or serialize a catalog.
    if (changedDocument != null &&
        (changedDocument.isDragging ||
            _revisions[changedDocument.document.id] ==
                changedDocument.document.revision)) {
      return;
    }
    var changed = false;
    final records = [..._catalog.projects];
    for (final controller
        in changedDocument == null ? workspace.documents : [changedDocument]) {
      final id = controller.document.id;
      final index = records.indexWhere((p) => p.id == id);
      final revision = controller.document.revision;
      if (index < 0) {
        records.add(WorkspaceProject(id: id));
        changed = true;
      } else if (_revisions[id] != null &&
          _revisions[id] != revision &&
          !controller.isDragging) {
        records[index] = records[index].copyWith(modifiedAt: clock());
        changed = true;
      }
      if (!controller.isDragging) _revisions[id] = revision;
    }
    if (changed) _replace(projects: records);
  }

  void _replace({
    List<WorkspaceFolder>? folders,
    List<WorkspaceProject>? projects,
  }) {
    _catalog = WorkspaceCatalog(
      revision: _catalog.revision + 1,
      folders: folders ?? _catalog.folders,
      projects: projects ?? _catalog.projects,
    );
    if (_loaded && store != null && persistenceError == null) {
      _writeTimer?.cancel();
      _writeTimer = Timer(const Duration(milliseconds: 350), () {
        flush();
      });
    }
    notifyListeners();
  }

  Future<void> flush() {
    _writeTimer?.cancel();
    // Never overwrite unreadable metadata with an empty in-memory catalog.
    if (store == null || !_loaded || _loadFailed) return _writeQueue;
    final snapshot = _catalog;
    _writeQueue = _writeQueue.then((_) async {
      try {
        await store!.saveWorkspaceCatalog(snapshot);
        if (!_disposed && persistenceError != null) {
          persistenceError = null;
          notifyListeners();
        }
      } on Object catch (error) {
        if (!_disposed) {
          persistenceError = 'No se pudo guardar la organización: $error';
          notifyListeners();
        }
      }
    });
    return _writeQueue;
  }

  Future<void> retryPersistence() async {
    if (_loadFailed) await load();
    await flush();
  }

  List<HomeProject> projectsInFolder(String id) {
    final result = projects.where((p) => isInFolder(p.folderId, id)).toList();
    result.sort(
      (a, b) => (b.modifiedAt ?? DateTime(1970)).compareTo(
        a.modifiedAt ?? DateTime(1970),
      ),
    );
    return result;
  }

  String folderEditedLabel(HomeFolder folder) {
    final latest = projectsInFolder(folder.id).firstOrNull;
    return latest?.modifiedAt == null
        ? folder.createdLabel
        : latest!.lastEditedLabel;
  }

  HomeFolder addFolder(String name, {String? parentId}) {
    if (parentId != null && !folders.any((f) => f.id == parentId)) {
      throw ArgumentError('Unknown folder parent');
    }
    final folder = WorkspaceFolder(
      id: 'folder-${clock().microsecondsSinceEpoch}-${++_sequence}',
      name: name.trim(),
      parentId: parentId,
      createdAt: clock(),
    );
    _replace(folders: [..._catalog.folders, folder]);
    return HomeFolder(folder, clock());
  }

  HomeProject addProject({
    required String name,
    required int width,
    required int height,
    String? folderId,
  }) {
    if (name.trim().isEmpty ||
        name.trim().length > 512 ||
        name.contains('\u0000') ||
        width <= 0 ||
        height <= 0 ||
        width > 32768 ||
        height > 32768 ||
        (folderId != null && !folders.any((f) => f.id == folderId))) {
      throw ArgumentError('Invalid project size/folder');
    }
    final created = workspace.createDocument(
      name: name,
      size: Size2(width.toDouble(), height.toDouble()),
    );
    final now = clock();
    final record = WorkspaceProject(
      id: created.document.id,
      folderId: folderId,
      createdAt: now,
      modifiedAt: now,
    );
    _replace(
      projects: [record, ..._catalog.projects.where((p) => p.id != record.id)],
    );
    return projectFor(created);
  }

  HomeProject duplicateProject(HomeProject project) {
    final name = uniqueProjectName('${project.name} copia');
    final duplicate = workspace.duplicate(project.controller);
    final now = clock();
    final record = WorkspaceProject(
      id: duplicate.document.id,
      name: name,
      folderId: project.folderId,
      createdAt: now,
      modifiedAt: now,
    );
    _replace(
      projects: [record, ..._catalog.projects.where((p) => p.id != record.id)],
    );
    workspace.showHome();
    return projectFor(duplicate);
  }

  void renameFolder(HomeFolder folder, String name) => _replace(
    folders: [
      for (final f in _catalog.folders)
        f.id == folder.id ? f.copyWith(name: name.trim()) : f,
    ],
  );
  void renameProject(HomeProject project, String name) => _replace(
    projects: [
      for (final p in _catalog.projects)
        p.id == project.id
            ? p.copyWith(name: name.trim(), modifiedAt: clock())
            : p,
    ],
  );
  void moveProject(HomeProject project, String? folderId) {
    if (folderId != null && !folders.any((f) => f.id == folderId)) {
      throw ArgumentError('Unknown destination');
    }
    _replace(
      projects: [
        for (final p in _catalog.projects)
          p.id == project.id
              ? p.copyWith(folderId: folderId, clearFolder: folderId == null)
              : p,
      ],
    );
  }

  bool canMoveFolder(HomeFolder folder, String? parentId) {
    if (parentId == null) return true;
    final seen = <String>{};
    while (parentId != null && seen.add(parentId)) {
      if (parentId == folder.id || isFolderTrashed(parentId)) return false;
      final parent = _catalog.folders
          .where((f) => f.id == parentId)
          .firstOrNull;
      if (parent == null) return false;
      parentId = parent.parentId;
    }
    return true;
  }

  void moveFolder(HomeFolder folder, String? parentId) {
    if (!canMoveFolder(folder, parentId)) {
      throw ArgumentError('Invalid folder move');
    }
    _replace(
      folders: [
        for (final f in _catalog.folders)
          f.id == folder.id
              ? f.copyWith(parentId: parentId, clearParent: parentId == null)
              : f,
      ],
    );
  }

  bool trashProject(HomeProject project) {
    if (project.controller.isBusy || project.controller.isDragging) {
      return false;
    }
    workspace.closeTab(project.controller);
    _replace(
      projects: [
        for (final p in _catalog.projects)
          p.id == project.id ? p.copyWith(trashed: true) : p,
      ],
    );
    return true;
  }

  bool trashFolder(HomeFolder folder) {
    final targets = projects
        .where((p) => isInFolder(p.folderId, folder.id))
        .toList();
    if (targets.any((p) => p.controller.isBusy || p.controller.isDragging)) {
      return false;
    }
    for (final target in targets) {
      workspace.closeTab(target.controller);
    }
    _replace(
      folders: [
        for (final f in _catalog.folders)
          f.id == folder.id ? f.copyWith(trashed: true) : f,
      ],
    );
    return true;
  }

  void restoreProject(HomeProject project) => _replace(
    projects: [
      for (final p in _catalog.projects)
        p.id == project.id
            ? p.copyWith(
                trashed: false,
                clearFolder: isFolderTrashed(p.folderId),
              )
            : p,
    ],
  );
  void restoreFolder(HomeFolder folder) => _replace(
    folders: [
      for (final f in _catalog.folders)
        f.id == folder.id
            ? f.copyWith(
                trashed: false,
                clearParent: isFolderTrashed(f.parentId),
              )
            : f,
    ],
  );
  bool isInFolder(String? id, String ancestor) {
    final seen = <String>{};
    while (id != null && seen.add(id)) {
      if (id == ancestor) return true;
      id = _catalog.folders.where((f) => f.id == id).firstOrNull?.parentId;
    }
    return false;
  }

  String uniqueProjectName(String base) {
    var candidate = base, suffix = 2;
    while (projects.any(
      (p) => p.name.toLowerCase() == candidate.toLowerCase(),
    )) {
      candidate = '$base ${suffix++}';
    }
    return candidate;
  }

  HomeProject importProject(String source, {String? folderId}) {
    if (folderId != null && !folders.any((f) => f.id == folderId)) {
      throw ArgumentError('Unknown destination');
    }
    if (utf8.encode(source).length > 16 * 1024 * 1024) {
      throw const FormatException('El proyecto supera 16 MiB');
    }
    final document = const DocumentCodec().decode(source);
    final imported = workspace.importDocument(document);
    final now = clock();
    final record = WorkspaceProject(
      id: imported.document.id,
      folderId: folderId,
      createdAt: now,
      modifiedAt: now,
    );
    _replace(
      projects: [record, ..._catalog.projects.where((p) => p.id != record.id)],
    );
    return projectFor(imported);
  }

  /// Only fresh sessions receive creation dates; legacy files remain unknown.
  void registerNewProject(EditorController controller) {
    final now = clock();
    final record = WorkspaceProject(
      id: controller.document.id,
      createdAt: now,
      modifiedAt: now,
    );
    _replace(
      projects: [record, ..._catalog.projects.where((p) => p.id != record.id)],
    );
    _revisions[record.id] = controller.document.revision;
  }

  @override
  void dispose() {
    _disposed = true;
    _writeTimer?.cancel();
    super.dispose();
  }
}
