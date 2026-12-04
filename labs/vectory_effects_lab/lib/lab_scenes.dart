import 'package:vectory/vectory_effects_lab.dart';

enum LabScene {
  wallReference,
  wall,
  studio,
  text,
  rectangle,
  circle,
  star,
  combined,
  stress,
}

String sceneName(LabScene s) => switch (s) {
  LabScene.wallReference => 'Pared · referencia',
  LabScene.wall => 'Pared',
  LabScene.studio => 'Suelo',
  LabScene.text => 'Texto',
  LabScene.rectangle => 'Rectángulo',
  LabScene.circle => 'Círculo',
  LabScene.star => 'Estrella',
  LabScene.combined => 'Combinados',
  LabScene.stress => 'Estrés (64)',
};
final _gradient = FillGradient(
  kind: GradientKind.linear,
  angle: 25,
  stops: const [
    GradientStop(0, ArgbColor(0xff7854ff)),
    GradientStop(1, ArgbColor(0xffd928c4)),
  ],
);
final labScenes = <LabScene, List<DocumentNode>>{
  LabScene.wallReference: [
    RectangleNode(
      id: 'wall-card',
      name: 'Tarjeta',
      position: const Vec2(329, 169),
      size: const Size2(302, 302),
      fill: const ArgbColor(0xffffffff),
      cornerRadii: const CornerRadii.all(64),
    ),
  ],
  LabScene.wall: [
    RectangleNode(
      id: 'wall-card',
      name: 'Tarjeta',
      position: const Vec2(110, 140),
      size: const Size2(320, 280),
      fill: const ArgbColor(0xffffffff),
      gradient: _gradient,
      cornerRadii: const CornerRadii.all(28),
    ),
    const TextNode(
      id: 'wall-text',
      name: 'Texto',
      position: Vec2(495, 145),
      size: Size2(350, 115),
      text: 'Vectory',
      fontSize: 76,
      color: ArgbColor(0xff7854ff),
    ),
    const ShapeNode(
      id: 'wall-circle',
      name: 'Círculo',
      position: Vec2(520, 325),
      size: Size2(165, 165),
      kind: ShapeKind.ellipse,
      fill: ArgbColor(0xff2fbcad),
    ),
    const ShapeNode(
      id: 'wall-star',
      name: 'Estrella',
      position: Vec2(720, 335),
      size: Size2(150, 150),
      kind: ShapeKind.star,
      fill: ArgbColor(0xffffb956),
    ),
  ],
  LabScene.studio: [
    RectangleNode(
      id: 'studio-card',
      name: 'Tarjeta',
      position: const Vec2(105, 145),
      size: const Size2(300, 240),
      fill: const ArgbColor(0xffffffff),
      gradient: _gradient,
      cornerRadii: const CornerRadii.all(28),
    ),
    const TextNode(
      id: 'studio-text',
      name: 'Texto',
      position: Vec2(505, 160),
      size: Size2(350, 115),
      text: 'Studio',
      fontSize: 92,
      color: ArgbColor(0xff7854ff),
    ),
    const ShapeNode(
      id: 'studio-star',
      name: 'Estrella',
      position: Vec2(585, 330),
      size: Size2(175, 175),
      kind: ShapeKind.star,
      fill: ArgbColor(0xffffb956),
    ),
  ],
  LabScene.text: [
    const TextNode(
      id: 'text',
      name: 'Vectory',
      position: Vec2(205, 245),
      size: Size2(620, 150),
      text: 'Vectory',
      fontSize: 112,
      color: ArgbColor(0xff835aff),
    ),
  ],
  LabScene.rectangle: [
    RectangleNode(
      id: 'rectangle',
      name: 'Tarjeta',
      position: const Vec2(290, 200),
      size: const Size2(360, 240),
      fill: const ArgbColor(0xffffffff),
      gradient: _gradient,
      cornerRadii: const CornerRadii.all(32),
    ),
  ],
  LabScene.circle: [
    const ShapeNode(
      id: 'circle',
      name: 'Círculo',
      position: Vec2(340, 180),
      size: Size2(280, 280),
      kind: ShapeKind.ellipse,
      fill: ArgbColor(0xff2fbcad),
    ),
  ],
  LabScene.star: [
    ShapeNode(
      id: 'star',
      name: 'Estrella',
      position: const Vec2(330, 170),
      size: const Size2(300, 300),
      kind: ShapeKind.star,
      fill: const ArgbColor(0xffffbd59),
      borderStack: BorderStack([
        NodeBorder(
          widths: const BorderWidths.all(4),
          color: const ArgbColor(0xff9254ff),
          alignment: BorderAlignment.outside,
        ),
      ]),
    ),
  ],
  LabScene.combined: [
    RectangleNode(
      id: 'combined-card',
      name: 'Tarjeta con bordes',
      position: const Vec2(125, 165),
      size: const Size2(350, 260),
      fill: const ArgbColor(0xffffffff),
      gradient: _gradient,
      cornerRadii: const CornerRadii.all(28),
      borderStack: BorderStack([
        NodeBorder(
          color: const ArgbColor(0xffffffff),
          widths: const BorderWidths.all(3),
        ),
        NodeBorder(
          color: const ArgbColor(0xff483079),
          widths: const BorderWidths.all(5),
          alignment: BorderAlignment.outside,
        ),
      ]),
    ),
    const TextNode(
      id: 'combined-text',
      name: 'Texto',
      position: Vec2(555, 180),
      size: Size2(300, 100),
      text: 'Efectos',
      fontSize: 64,
      color: ArgbColor(0xff7854ff),
    ),
    const ShapeNode(
      id: 'combined-circle',
      name: 'Círculo',
      position: Vec2(585, 320),
      size: Size2(150, 150),
      kind: ShapeKind.ellipse,
      fill: ArgbColor(0xff2fbcad),
    ),
  ],
  LabScene.stress: [
    for (var i = 0; i < 64; i++)
      RectangleNode(
        id: 'stress-$i',
        name: 'Forma ${i + 1}',
        position: Vec2(75 + (i % 8) * 103.0, 50 + (i ~/ 8) * 71.0),
        size: const Size2(72, 44),
        fill: ArgbColor(i.isEven ? 0xff835aff : 0xff2fbcad),
        cornerRadii: const CornerRadii.all(8),
      ),
  ],
};
Set<String> get labNodeIds => {
  for (final nodes in labScenes.values)
    for (final n in nodes) n.id,
};
