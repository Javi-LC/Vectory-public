import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:vectory/vectory_effects_lab.dart';

final class EffectsLabController extends ChangeNotifier {
  EffectsLabController() {
    for (final id in [
      'text',
      'rectangle',
      'circle',
      'star',
      'combined-card',
      'combined-text',
      'combined-circle',
      for (var i = 0; i < 64; i++) 'stress-$i',
    ]) {
      _effects[id] = [OuterShadow()];
    }
    for (final id in ['studio-card', 'studio-text', 'studio-star']) {
      _effects[id] = [
        OuterShadow(
          kind: ShadowKind.studio,
          color: const ArgbColor(0x90000000),
          blur: 32,
        ),
      ];
    }
    for (final id in ['wall-card', 'wall-text', 'wall-circle', 'wall-star']) {
      _effects[id] = [
        OuterShadow(
          kind: ShadowKind.wall,
          color: const ArgbColor(0x48000000),
          blur: 24,
        ),
      ];
    }
  }
  static const maximumShadows = 16;
  Map<String, List<OuterShadow>> _effects = {};
  final _undo = <Map<String, List<OuterShadow>>>[];
  final _redo = <Map<String, List<OuterShadow>>>[];
  Map<String, List<OuterShadow>>? _before;
  String? editingNode;
  int? editingIndex;
  int session = 0;
  bool get canUndo => _undo.isNotEmpty || _before != null;
  bool get canRedo => _redo.isNotEmpty;
  List<OuterShadow> shadows(String id) =>
      List.unmodifiable(_effects[id] ?? const []);
  Map<String, List<OuterShadow>> _snapshot() => {
    for (final e in _effects.entries) e.key: List.unmodifiable(e.value),
  };
  bool _same(
    Map<String, List<OuterShadow>> a,
    Map<String, List<OuterShadow>> b,
  ) =>
      a.length == b.length &&
      a.entries.every((e) => listEquals(e.value, b[e.key]));
  void edit(String id, int index) {
    commit();
    if (index < 0 || index >= shadows(id).length) return;
    _before = _snapshot();
    editingNode = id;
    editingIndex = index;
    session++;
    notifyListeners();
  }

  void add(String id) {
    commit();
    if (shadows(id).length >= maximumShadows) return;
    _before = _snapshot();
    _effects[id] = [...shadows(id), OuterShadow()];
    editingNode = id;
    editingIndex = shadows(id).length - 1;
    session++;
    notifyListeners();
  }

  void preview(OuterShadow value) {
    final id = editingNode, index = editingIndex;
    if (id == null || index == null) return;
    final next = shadows(id).toList();
    next[index] = value;
    _effects[id] = next;
    notifyListeners();
  }

  void commit() {
    final before = _before;
    if (before == null) return;
    if (!_same(before, _effects)) {
      _undo.add(before);
      if (_undo.length > 100) _undo.removeAt(0);
      _redo.clear();
    }
    _before = null;
    editingNode = null;
    editingIndex = null;
    notifyListeners();
  }

  void cancel() {
    if (_before case final before?) {
      _effects = before;
      _before = null;
      editingNode = null;
      editingIndex = null;
      notifyListeners();
    }
  }

  void remove(String id, int index) {
    commit();
    final before = _snapshot(), next = shadows(id).toList();
    next.removeAt(index);
    if (next.isEmpty) {
      _effects.remove(id);
    } else {
      _effects[id] = next;
    }
    _undo.add(before);
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
    notifyListeners();
  }

  void undo() {
    commit();
    if (_undo.isEmpty) return;
    _redo.add(_snapshot());
    _effects = _undo.removeLast();
    notifyListeners();
  }

  void redo() {
    commit();
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    _effects = _redo.removeLast();
    notifyListeners();
  }

  String encode() {
    commit();
    return const JsonEncoder.withIndent('  ').convert({
      'effectsLabVersion': 3,
      'shadows': {
        for (final e in _effects.entries)
          e.key: [
            for (final s in e.value)
              {
                'kind': s.kind.name,
                'projection': {
                  'length': s.projection.length,
                  'angle': s.projection.angle,
                  'elevation': s.projection.elevation,
                },
                'wall': {
                  'separation': s.wall.separation,
                  'angle': s.wall.angle,
                },
                'fill': SavedFill(s.color, s.gradient).toJson(),
                'x': s.offset.x,
                'y': s.offset.y,
                'blur': s.blur,
                'spread': s.spread,
                'enabled': s.enabled,
                'target': s.textTarget.name,
              },
          ],
      },
    });
  }

  void decode(String source, Set<String> knownIds) {
    if (source.length > 2000000) {
      throw const FormatException('Ajustes demasiado grandes');
    }
    final root = jsonDecode(source);
    if (root is! Map ||
        root['effectsLabVersion'] is! int ||
        (root['effectsLabVersion'] != 1 &&
            root['effectsLabVersion'] != 2 &&
            root['effectsLabVersion'] != 3) ||
        root['shadows'] is! Map) {
      throw const FormatException('Formato de Lab no compatible');
    }
    final version = root['effectsLabVersion'];
    if (root.length != 2 ||
        root.keys.toSet().difference({
          'effectsLabVersion',
          'shadows',
        }).isNotEmpty) {
      throw const FormatException('Campos de Lab no válidos');
    }
    final next = <String, List<OuterShadow>>{};
    final entries = root['shadows'] as Map;
    for (final e in entries.entries) {
      if (e.key is! String ||
          !knownIds.contains(e.key) ||
          e.value is! List ||
          (e.value as List).length > maximumShadows) {
        throw const FormatException('Objeto o lista no válido');
      }
      final values = <OuterShadow>[];
      for (final value in e.value as List) {
        if (value is! Map || value['enabled'] is! bool) {
          throw const FormatException('Sombra no válida');
        }
        final keys = {
          if (version >= 2) 'kind',
          if (version >= 2) 'projection',
          if (version == 3) 'wall',
          'fill',
          'x',
          'y',
          'blur',
          'spread',
          'enabled',
          'target',
        };
        if (value.length != keys.length ||
            value.keys.toSet().difference(keys).isNotEmpty) {
          throw const FormatException('Campos de sombra no válidos');
        }
        final target = TextBorderTarget.values
            .where((t) => t.name == value['target'])
            .firstOrNull;
        if (target == null) throw const FormatException('Contorno no válido');
        double number(String key) {
          final v = value[key];
          if (v is! num || !v.isFinite) {
            throw const FormatException('Número no válido');
          }
          return v.toDouble();
        }

        final fill = SavedFill.fromJson(value['fill']);
        try {
          var kind = ShadowKind.traditional;
          var projection = ShadowProjection.defaults;
          var wall = ShadowWallProjection.defaults;
          if (version >= 2) {
            final parsed = ShadowKind.values
                .where((k) => k.name == value['kind'])
                .firstOrNull;
            if (parsed == null || (version == 2 && parsed == ShadowKind.wall)) {
              throw const FormatException('Tipo de sombra no válido');
            }
            kind = parsed;
            final intent = value['projection'];
            if (intent is! Map ||
                intent.keys.toSet().difference({
                  'length',
                  'angle',
                  'elevation',
                }).isNotEmpty ||
                intent.length != 3) {
              throw const FormatException('Proyección de sombra no válida');
            }
            double projectedNumber(String key) {
              final number = intent[key];
              if (number is! num || !number.isFinite) {
                throw const FormatException('Número de proyección no válido');
              }
              return number.toDouble();
            }

            projection = ShadowProjection(
              length: projectedNumber('length'),
              angle: projectedNumber('angle'),
              elevation: projectedNumber('elevation'),
            );
          }
          if (version == 3) {
            final intent = value['wall'];
            if (intent is! Map ||
                intent.length != 2 ||
                intent.keys.toSet().difference({
                  'separation',
                  'angle',
                }).isNotEmpty) {
              throw const FormatException('Proyección de pared no válida');
            }
            double wallNumber(String key) {
              final number = intent[key];
              if (number is! num || !number.isFinite) {
                throw const FormatException('Número de pared no válido');
              }
              return number.toDouble();
            }

            wall = ShadowWallProjection(
              separation: wallNumber('separation'),
              angle: wallNumber('angle'),
            );
          }
          values.add(
            OuterShadow(
              kind: kind,
              projection: projection,
              wall: wall,
              color: fill.color,
              gradient: fill.gradient,
              offset: Vec2(number('x'), number('y')),
              blur: number('blur'),
              spread: number('spread'),
              enabled: value['enabled'],
              textTarget: target,
            ),
          );
        } on ArgumentError {
          throw const FormatException('Sombra fuera de límites');
        }
      }
      if (values.isNotEmpty) next[e.key as String] = values;
    }
    commit();
    if (_same(next, _effects)) return;
    _undo.add(_snapshot());
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
    _effects = next;
    notifyListeners();
  }
}
