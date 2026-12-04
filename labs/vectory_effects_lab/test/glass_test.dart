import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/vectory_effects_lab.dart';
import 'package:vectory_effects_lab/glass_lab_controller.dart';

void main() {
  test('glass intent validates each finite range without Flutter values', () {
    for (final v in [-.1, 32.1, double.nan, double.infinity]) {
      expect(() => GlassMaterial(blur: v), throwsArgumentError);
    }
    for (final v in [-.1, 24.1, double.nan, double.infinity]) {
      expect(() => GlassMaterial(refraction: v), throwsArgumentError);
    }
    for (final v in [3.9, 40.1, double.nan, double.infinity]) {
      expect(() => GlassMaterial(thickness: v), throwsArgumentError);
    }
    for (final v in [-.1, 1.1, double.nan, double.infinity]) {
      expect(() => GlassMaterial(reflection: v), throwsArgumentError);
    }
    expect(GlassMaterial(), GlassMaterial.regular);
    expect(GlassMaterial.regular.copyWith(), GlassMaterial.regular);
    expect(
      GlassMaterial.regular.copyWith().hashCode,
      GlassMaterial.regular.hashCode,
    );
    expect(GlassMaterial.clear, isNot(GlassMaterial.regular));
  });
  test('one glass session commits once, cancels exactly and keeps redo', () {
    final c = GlassLabController();
    addTearDown(c.dispose);
    c.edit();
    c.commit();
    expect(c.canUndo, isFalse);
    c.edit();
    c.preview(GlassMaterial.clear);
    c.preview(GlassMaterial.clear.copyWith(blur: 4));
    c.commit();
    c.undo();
    expect(c.material, GlassMaterial.regular);
    expect(c.canUndo, isFalse);
    c.edit();
    c.preview(GlassMaterial(blur: 20));
    c.cancel();
    expect(c.material, GlassMaterial.regular);
    expect(c.canRedo, isTrue);
    c.redo();
    expect(c.material.blur, 4);
    c.preview(GlassMaterial(blur: 30));
    expect(c.material.blur, 4);
  });
  test(
    'glass settings round-trip and invalid paste preserves active preview',
    () {
      final c = GlassLabController(), other = GlassLabController();
      addTearDown(c.dispose);
      addTearDown(other.dispose);
      c.edit();
      c.preview(GlassMaterial.clear);
      final encoded = c.encode();
      other.decode(encoded);
      expect(other.material, GlassMaterial.clear);
      other.undo();
      expect(other.material, GlassMaterial.regular);
      c.edit();
      c.preview(GlassMaterial(blur: 5));
      final data = jsonDecode(encoded) as Map<String, dynamic>;
      for (final edit in [
        {'blur': 33},
        {'reflection': 'hi'},
        {'tint': -1},
        {'unexpected': 0},
        {'glassLabVersion': 3},
      ]) {
        expect(
          () => c.decode(jsonEncode({...data, ...edit})),
          throwsA(anything),
        );
        expect(c.material.blur, 5);
        expect(c.editing, isTrue);
      }
      c.cancel();
      expect(c.material, GlassMaterial.clear);
    },
  );
}
