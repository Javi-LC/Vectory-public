import 'dart:convert';

/// Workspace organization is independent of document contents and format.
/// Unknown dates remain unknown; UI must not invent creation/modification dates.
final class WorkspaceFolder {
  const WorkspaceFolder({
    required this.id,
    required this.name,
    this.parentId,
    this.createdAt,
    this.trashed = false,
  });
  final String id, name;
  final String? parentId;
  final DateTime? createdAt;
  final bool trashed;
  WorkspaceFolder copyWith({
    String? name,
    String? parentId,
    bool clearParent = false,
    bool? trashed,
  }) => WorkspaceFolder(
    id: id,
    name: name ?? this.name,
    parentId: clearParent ? null : parentId ?? this.parentId,
    createdAt: createdAt,
    trashed: trashed ?? this.trashed,
  );
}

final class WorkspaceProject {
  const WorkspaceProject({
    required this.id,
    this.name,
    this.folderId,
    this.createdAt,
    this.modifiedAt,
    this.trashed = false,
  });
  final String id;
  final String? name, folderId;
  final DateTime? createdAt, modifiedAt;
  final bool trashed;
  WorkspaceProject copyWith({
    String? name,
    String? folderId,
    bool clearFolder = false,
    DateTime? modifiedAt,
    bool? trashed,
  }) => WorkspaceProject(
    id: id,
    name: name ?? this.name,
    folderId: clearFolder ? null : folderId ?? this.folderId,
    createdAt: createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
    trashed: trashed ?? this.trashed,
  );
}

final class WorkspaceCatalog {
  WorkspaceCatalog({
    this.revision = 0,
    Iterable<WorkspaceFolder> folders = const [],
    Iterable<WorkspaceProject> projects = const [],
  }) : folders = List.unmodifiable(folders),
       projects = List.unmodifiable(projects) {
    if (revision < 0 || this.folders.length + this.projects.length > 10000) {
      throw const FormatException('Invalid workspace catalog size/revision');
    }
    final byId = <String, WorkspaceFolder>{};
    for (final folder in this.folders) {
      _id(folder.id);
      _name(folder.name);
      if (byId.containsKey(folder.id)) {
        throw const FormatException('Duplicate folder');
      }
      byId[folder.id] = folder;
    }
    for (final folder in this.folders) {
      final visited = <String>{folder.id};
      var parent = folder.parentId;
      while (parent != null) {
        if (!visited.add(parent) ||
            visited.length > 128 ||
            !byId.containsKey(parent)) {
          throw const FormatException('Invalid folder hierarchy');
        }
        parent = byId[parent]!.parentId;
      }
    }
    final ids = <String>{};
    for (final project in this.projects) {
      _id(project.id);
      if (!ids.add(project.id)) {
        throw const FormatException('Duplicate project');
      }
      if (project.name != null) _name(project.name!);
      if (project.folderId != null && !byId.containsKey(project.folderId)) {
        throw const FormatException('Unknown project folder');
      }
    }
  }
  final int revision;
  final List<WorkspaceFolder> folders;
  final List<WorkspaceProject> projects;

  String encode() => jsonEncode({
    'workspaceVersion': 1,
    'revision': revision,
    'folders': [
      for (final f in folders)
        {
          'id': f.id,
          'name': f.name,
          'parentId': f.parentId,
          'createdAt': f.createdAt?.toUtc().toIso8601String(),
          'trashed': f.trashed,
        },
    ],
    'projects': [
      for (final p in projects)
        {
          'id': p.id,
          'name': p.name,
          'folderId': p.folderId,
          'createdAt': p.createdAt?.toUtc().toIso8601String(),
          'modifiedAt': p.modifiedAt?.toUtc().toIso8601String(),
          'trashed': p.trashed,
        },
    ],
  });

  factory WorkspaceCatalog.decode(String source) {
    final data = jsonDecode(source);
    if (data is! Map<String, dynamic> ||
        data['workspaceVersion'] != 1 ||
        data['revision'] is! int ||
        data['folders'] is! List ||
        data['projects'] is! List) {
      throw const FormatException('Unsupported workspace catalog');
    }
    if ((data['folders'] as List).length + (data['projects'] as List).length >
        10000) {
      throw const FormatException('Workspace catalog exceeds item limit');
    }
    return WorkspaceCatalog(
      revision: data['revision'] as int,
      folders: [
        for (final item in data['folders'] as List)
          WorkspaceFolder(
            id: _text(item, 'id'),
            name: _text(item, 'name'),
            parentId: _optionalText(item, 'parentId'),
            createdAt: _date(item, 'createdAt'),
            trashed: _flag(item),
          ),
      ],
      projects: [
        for (final item in data['projects'] as List)
          WorkspaceProject(
            id: _text(item, 'id'),
            name: _optionalText(item, 'name'),
            folderId: _optionalText(item, 'folderId'),
            createdAt: _date(item, 'createdAt'),
            modifiedAt: _date(item, 'modifiedAt'),
            trashed: _flag(item),
          ),
      ],
    );
  }
  static String _text(dynamic item, String key) {
    if (item is! Map<String, dynamic> || item[key] is! String) {
      throw FormatException('Invalid catalog $key');
    }
    return item[key] as String;
  }

  static String? _optionalText(dynamic item, String key) {
    if (item is! Map<String, dynamic>) {
      throw const FormatException('Invalid catalog item');
    }
    return item[key] == null ? null : _text(item, key);
  }

  static bool _flag(dynamic item) {
    if (item is! Map<String, dynamic> || item['trashed'] is! bool) {
      throw const FormatException('Invalid trash flag');
    }
    return item['trashed'] as bool;
  }

  static DateTime? _date(dynamic item, String key) {
    final raw = _optionalText(item, key);
    if (raw == null) return null;
    final value = DateTime.tryParse(raw);
    if (value == null) throw FormatException('Invalid catalog $key');
    return value.toUtc();
  }

  static void _id(String value) {
    if (value.length > 160 || !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(value)) {
      throw const FormatException('Invalid catalog identity');
    }
  }

  static void _name(String value) {
    if (value.trim().isEmpty ||
        value.length > 512 ||
        value.contains('\u0000')) {
      throw const FormatException('Invalid catalog name');
    }
  }
}

abstract interface class WorkspaceCatalogStore {
  Future<WorkspaceCatalog?> loadWorkspaceCatalog();
  Future<void> saveWorkspaceCatalog(WorkspaceCatalog catalog);
}
