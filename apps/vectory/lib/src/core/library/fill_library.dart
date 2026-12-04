import 'dart:convert';

import '../model/vectory_document.dart';

final class SavedFill {
  const SavedFill(this.color, [this.gradient]);
  final ArgbColor color;
  final FillGradient? gradient;
  @override
  bool operator ==(Object other) =>
      other is SavedFill && other.color == color && other.gradient == gradient;
  @override
  int get hashCode => Object.hash(color, gradient);

  Map<String, Object?> toJson() => {
    'color': color.value,
    if (gradient case final g?)
      'gradient': {
        'kind': g.kind.name,
        'angle': g.angle,
        'center': {'x': g.center.x, 'y': g.center.y},
        'radius': g.radius,
        'stops': [
          for (final stop in g.stops)
            {'position': stop.position, 'color': stop.color.value},
        ],
      },
  };
  static SavedFill fromJson(Object? value) {
    final map = _map(value);
    final color = _color(map['color']);
    if (map['gradient'] == null) return SavedFill(color);
    final g = _map(map['gradient']);
    final kind = GradientKind.values
        .where((kind) => kind.name == g['kind'])
        .firstOrNull;
    if (kind == null) throw const FormatException('Unknown gradient kind');
    final stops = _list(g['stops'], 32);
    final center = _map(g['center']);
    try {
      return SavedFill(
        color,
        FillGradient(
          kind: kind,
          angle: _number(g['angle']),
          center: Vec2(_number(center['x']), _number(center['y'])),
          radius: _number(g['radius']),
          stops: [
            for (final value in stops)
              GradientStop(
                _number(_map(value)['position']),
                _color(_map(value)['color']),
              ),
          ],
        ),
      );
    } on ArgumentError {
      throw const FormatException('Invalid gradient');
    }
  }
}

SavedFill? savedFillOf(DocumentNode? node) => switch (node) {
  RectangleNode() => SavedFill(node.fill, node.gradient),
  ShapeNode() => SavedFill(node.fill, node.gradient),
  TextNode() => SavedFill(node.color, node.gradient),
  _ => null,
};

final class FillFolder {
  FillFolder({
    required this.id,
    required this.name,
    required List<SavedFill> fills,
  }) : fills = List.unmodifiable(fills);
  final String id;
  final String name;
  final List<SavedFill> fills;
}

final class FillLibrary {
  FillLibrary({
    this.revision = 0,
    this.nextId = 1,
    required List<FillFolder> folders,
    List<SavedFill> recents = const [],
  }) : folders = List.unmodifiable(folders),
       recents = List.unmodifiable(recents) {
    if (revision < 0 ||
        nextId < 1 ||
        folders.isEmpty ||
        folders.length > 100 ||
        recents.length > 6 ||
        folders.fold<int>(0, (count, folder) => count + folder.fills.length) >
            2048) {
      throw ArgumentError('Invalid fill library size');
    }
    final ids = <String>{};
    for (final folder in folders) {
      if (folder.id.isEmpty ||
          !ids.add(folder.id) ||
          folder.name.trim().isEmpty ||
          folder.name.length > 60) {
        throw ArgumentError('Invalid library folder');
      }
    }
  }
  factory FillLibrary.empty() => FillLibrary(
    folders: [FillFolder(id: 'folder-0', name: 'Mis colores', fills: [])],
  );
  final int revision;
  final int nextId;
  final List<FillFolder> folders;
  final List<SavedFill> recents;
  String encode() => jsonEncode({
    'formatVersion': 1,
    'revision': revision,
    'nextId': nextId,
    'folders': [
      for (final folder in folders)
        {
          'id': folder.id,
          'name': folder.name,
          'fills': [for (final fill in folder.fills) fill.toJson()],
        },
    ],
    'recents': [for (final fill in recents) fill.toJson()],
  });
  static FillLibrary decode(String source) {
    final root = _map(jsonDecode(source));
    if (root['formatVersion'] != 1) {
      throw const FormatException('Unsupported fill library version');
    }
    try {
      return FillLibrary(
        revision: _integer(root['revision']),
        nextId: _integer(root['nextId']),
        folders: [
          for (final value in _list(root['folders'], 100))
            FillFolder(
              id: _string(_map(value)['id']),
              name: _string(_map(value)['name']),
              fills: [
                for (final fill in _list(_map(value)['fills'], 2048))
                  SavedFill.fromJson(fill),
              ],
            ),
        ],
        recents: [
          for (final fill in _list(root['recents'], 6))
            SavedFill.fromJson(fill),
        ],
      );
    } on ArgumentError {
      throw const FormatException('Invalid fill library');
    }
  }
}

abstract interface class FillLibraryStore {
  Future<FillLibrary?> load();
  Future<void> save(FillLibrary library);
}

Map<String, dynamic> _map(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Expected object');
  }
  return value;
}

List<dynamic> _list(Object? value, int limit) {
  if (value is! List || value.length > limit) {
    throw const FormatException('Invalid list');
  }
  return value;
}

int _integer(Object? value) {
  if (value is! int || value < 0) {
    throw const FormatException('Invalid integer');
  }
  return value;
}

String _string(Object? value) {
  if (value is! String) throw const FormatException('Expected string');
  return value;
}

double _number(Object? value) {
  if (value is! num || !value.toDouble().isFinite) {
    throw const FormatException('Invalid number');
  }
  return value.toDouble();
}

ArgbColor _color(Object? value) {
  final number = _integer(value);
  if (number > 0xffffffff) throw const FormatException('Invalid ARGB');
  return ArgbColor(number);
}
