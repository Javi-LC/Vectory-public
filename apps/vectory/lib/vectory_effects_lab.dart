/// Shared surface for the standalone Effects Lab. No Home/editor entrypoint.
library;

export 'src/core/model/vectory_document.dart';
export 'src/core/model/outer_shadow.dart';
export 'src/core/model/glass_material.dart';
export 'src/core/model/text_outline.dart'
    show initializeTextOutlineFont, textOutlineFor;
export 'src/core/library/fill_library.dart';
export 'src/application/fill_library_controller.dart';
export 'src/rendering/outer_shadow.dart';
export 'src/rendering/glass_material.dart';
export 'src/rendering/document_canvas_renderer.dart' show paintDocumentNode;
export 'src/rendering/node_border.dart' show paintNodeBorder, borderCanvasPath;
export 'src/rendering/fill_gradient.dart' show nodeFillPaint;
export 'src/presentation/editor_color_picker.dart';
export 'src/presentation/editor_color_swatch.dart';
export 'src/presentation/editor_color_values.dart';
export 'src/presentation/editor_shell_style.dart';
export 'src/presentation/editor_panel_controls.dart';
export 'src/presentation/editor_shadow_picker.dart';
export 'src/presentation/editor_glass_picker.dart';
