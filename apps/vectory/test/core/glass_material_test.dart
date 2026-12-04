import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/model/glass_material.dart';
import 'package:vectory/src/core/model/vectory_document.dart';

void main() {
  test('material defaults, copies and presets have value equality', () {
    final regular = GlassMaterial();
    expect(regular, GlassMaterial.regular);
    expect(regular.hashCode, GlassMaterial.regular.hashCode);
    expect(regular.copyWith(), regular);
    expect(regular.copyWith().hashCode, regular.hashCode);
    final changed = regular.copyWith(
      blur: 2,
      refraction: 3,
      thickness: 4,
      reflection: .2,
      tint: const ArgbColor(0x80445566),
    );
    expect(
      changed,
      GlassMaterial(
        blur: 2,
        refraction: 3,
        thickness: 4,
        reflection: .2,
        tint: const ArgbColor(0x80445566),
      ),
    );
    expect(changed, isNot(regular));
    expect({regular, regular.copyWith(), changed}, hasLength(2));
    expect(GlassMaterial.clear, isNot(regular));
    expect(GlassMaterial.clear.copyWith(), GlassMaterial.clear);
    expect(regular.copyWith(blur: 0), isNot(regular));
    expect(regular.copyWith(refraction: 0), isNot(regular));
    expect(regular.copyWith(thickness: 4), isNot(regular));
    expect(regular.copyWith(reflection: 0), isNot(regular));
    expect(regular.copyWith(tint: const ArgbColor(0)), isNot(regular));
  });

  test('material accepts exact authoring limits', () {
    expect(
      () => GlassMaterial(blur: 0, refraction: 0, thickness: 4, reflection: 0),
      returnsNormally,
    );
    expect(
      () =>
          GlassMaterial(blur: 32, refraction: 24, thickness: 40, reflection: 1),
      returnsNormally,
    );
  });

  for (final entry in <String, GlassMaterial Function(double)>{
    'blur': (value) => GlassMaterial(blur: value),
    'refraction': (value) => GlassMaterial(refraction: value),
    'thickness': (value) => GlassMaterial(thickness: value),
    'reflection': (value) => GlassMaterial(reflection: value),
  }.entries) {
    test('${entry.key} rejects non-finite values', () {
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => entry.value(value), throwsArgumentError);
      }
    });
  }

  test('constructor and copy reject values outside authoring limits', () {
    for (final build in <GlassMaterial Function()>[
      () => GlassMaterial(blur: -.01),
      () => GlassMaterial(blur: 32.01),
      () => GlassMaterial(refraction: -.01),
      () => GlassMaterial(refraction: 24.01),
      () => GlassMaterial(thickness: 3.99),
      () => GlassMaterial(thickness: 40.01),
      () => GlassMaterial(reflection: -.01),
      () => GlassMaterial(reflection: 1.01),
      () => GlassMaterial.regular.copyWith(blur: -1),
    ]) {
      expect(build, throwsArgumentError);
    }
  });

  final sample = VectoryDocument.sample();
  for (final original in <DocumentNode>[
    sample.nodeById('shape-1')!,
    sample.nodeById('text-1')!,
    const ShapeNode(
      id: 'star',
      name: 'Star',
      position: Vec2(10, 20),
      size: Size2(80, 100),
      kind: ShapeKind.star,
      fill: ArgbColor(0x80123456),
    ),
  ]) {
    test('${original.runtimeType} copies and transforms retain glass', () {
      final gradient = FillGradient(
        kind: GradientKind.linear,
        stops: const [
          GradientStop(0, ArgbColor(0xffff0000)),
          GradientStop(1, ArgbColor(0xff0000ff)),
        ],
      );
      final base = withBorders(withGradient(original, gradient), [
        NodeBorder(),
      ]);
      final glass = withGlass(base, GlassMaterial.regular);
      final equalCopy = withGlass(base, GlassMaterial.regular.copyWith());
      expect(glass, isNot(base));
      expect(glass, equalCopy);
      expect(glass.hashCode, equalCopy.hashCode);
      expect({glass, equalCopy, base}, hasLength(2));
      expect(gradientOf(glass), gradient);
      expect(bordersOf(glass), bordersOf(base));
      expect(glass.movedTo(const Vec2(40, 50)).glass, GlassMaterial.regular);
      expect(glass.withLayerState(locked: true).glass, GlassMaterial.regular);
      expect(withGlass(glass, null), base);
      expect(withGlass(glass, GlassMaterial.clear), isNot(glass));
    });
  }

  test('groups keep independent glass children and cannot acquire glass', () {
    final child = withGlass(sample.nodeById('shape-1')!, GlassMaterial.regular);
    final group = GroupNode(id: 'group', name: 'Group', children: [child]);
    expect(withGlass(group, GlassMaterial.regular), same(group));
    expect(group.glass, isNull);
    expect(
      group.movedTo(const Vec2(30, 40)).children.single.glass,
      GlassMaterial.regular,
    );
  });
}
