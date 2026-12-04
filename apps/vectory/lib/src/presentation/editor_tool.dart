import 'editor_icons.dart';

enum EditorCanvasMode {
  move('Posicionamiento', EditorGlyph.move, 'Posición'),
  size('Tamaño', EditorGlyph.size, 'Tamaño'),
  style('Apariencia', EditorGlyph.style, 'Apariencia'),
  vector('Geometría', EditorGlyph.vector, 'Geometría'),
  text('Texto', EditorGlyph.text, 'Texto');

  const EditorCanvasMode(this.label, this.icon, this.shortLabel);
  final String label;
  final EditorGlyph icon;
  final String shortLabel;
}
