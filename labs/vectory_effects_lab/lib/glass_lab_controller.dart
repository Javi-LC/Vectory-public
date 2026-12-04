import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:vectory/vectory_effects_lab.dart';

typedef _Snapshot = ({GlassMaterial material, String text, Vec2 position});

enum _Session { material, move, text }

final class GlassLabController extends ChangeNotifier {
  _Snapshot _value = (
    material: GlassMaterial.regular,
    text: 'GLASS',
    position: const Vec2(0, 0),
  );
  GlassMaterial get material => _value.material;
  String get text => _value.text;
  Vec2 get position => _value.position;
  _Snapshot? _before;
  _Session? _kind;
  final _undo = <_Snapshot>[], _redo = <_Snapshot>[];
  int session = 0;
  bool get editing => _kind == _Session.material;
  bool get moving => _kind == _Session.move;
  bool get canUndo => _before != null || _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  void _begin(_Session kind) {
    commit();
    _before = _value;
    _kind = kind;
    session++;
    notifyListeners();
  }

  void edit() => _begin(_Session.material);
  void startMove() => _begin(_Session.move);
  void preview(GlassMaterial next) {
    if (!editing) return;
    _value = (material: next, text: text, position: position);
    notifyListeners();
  }

  static void _validatePosition(Vec2 value) {
    if (!value.x.isFinite ||
        !value.y.isFinite ||
        value.x.abs() > 2000 ||
        value.y.abs() > 2000) {
      throw const FormatException('Invalid glass position');
    }
  }

  static void validateText(String value) {
    if (value.trim().isEmpty ||
        value.length > 24 ||
        value.contains(RegExp(r'[\x00-\x1F\x7F]'))) {
      throw const FormatException(
        'Usa una línea de texto de hasta 24 caracteres.',
      );
    }
  }

  void previewMove(Vec2 next) {
    if (!moving) return;
    _validatePosition(next);
    _value = (material: material, text: text, position: next);
    notifyListeners();
  }

  bool changeText(String next) {
    try {
      validateText(next);
    } on FormatException {
      return false;
    }
    if (next == text) return true;
    _begin(_Session.text);
    _value = (material: material, text: next, position: position);
    commit();
    return true;
  }

  void commit() {
    if (_before case final before?) {
      if (before != _value) {
        _undo.add(before);
        if (_undo.length > 100) _undo.removeAt(0);
        _redo.clear();
      }
      _before = null;
      _kind = null;
      notifyListeners();
    }
  }

  void cancel() {
    if (_before case final before?) {
      _value = before;
      _before = null;
      _kind = null;
      notifyListeners();
    }
  }

  void undo() {
    commit();
    if (_undo.isEmpty) return;
    _redo.add(_value);
    _value = _undo.removeLast();
    notifyListeners();
  }

  void redo() {
    commit();
    if (_redo.isEmpty) return;
    _undo.add(_value);
    _value = _redo.removeLast();
    notifyListeners();
  }

  String encode() {
    commit();
    return jsonEncode({
      'glassLabVersion': 2,
      'text': text,
      'position': {'x': position.x, 'y': position.y},
      'blur': material.blur,
      'refraction': material.refraction,
      'thickness': material.thickness,
      'reflection': material.reflection,
      'tint': material.tint.value,
    });
  }

  void decode(String source) {
    if (source.length > 2048) {
      throw const FormatException('Glass settings too large');
    }
    final data = jsonDecode(source);
    const keys = {
      'glassLabVersion',
      'blur',
      'refraction',
      'thickness',
      'reflection',
      'tint',
    };
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid glass settings');
    }
    final version = data['glassLabVersion'];
    final expected = {
      ...keys,
      if (version == 2) ...{'text', 'position'},
    };
    if (version is! int ||
        (version != 1 && version != 2) ||
        data.length != expected.length ||
        data.keys.any((key) => !expected.contains(key)) ||
        data['tint'] is! int ||
        data['tint'] < 0 ||
        data['tint'] > 0xffffffff) {
      throw const FormatException('Invalid glass settings');
    }
    double number(Map<String, dynamic> map, String key) {
      if (map[key] is! num) throw const FormatException('Invalid glass number');
      return (map[key] as num).toDouble();
    }

    final nextMaterial = GlassMaterial(
      blur: number(data, 'blur'),
      refraction: number(data, 'refraction'),
      thickness: number(data, 'thickness'),
      reflection: number(data, 'reflection'),
      tint: ArgbColor(data['tint'] as int),
    );
    var nextText = text;
    var nextPosition = position;
    if (version == 2) {
      if (data['text'] is! String ||
          data['position'] is! Map<String, dynamic>) {
        throw const FormatException('Invalid glass object');
      }
      nextText = data['text'] as String;
      validateText(nextText);
      final positionMap = data['position'] as Map<String, dynamic>;
      if (positionMap.length != 2 ||
          !positionMap.containsKey('x') ||
          !positionMap.containsKey('y')) {
        throw const FormatException('Invalid glass position');
      }
      nextPosition = Vec2(number(positionMap, 'x'), number(positionMap, 'y'));
      _validatePosition(nextPosition);
    }
    // Validate the whole object before changing an active preview or history.
    _begin(_Session.text);
    _value = (material: nextMaterial, text: nextText, position: nextPosition);
    commit();
  }
}
