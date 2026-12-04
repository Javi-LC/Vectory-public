import 'dart:convert';

import '../model/vectory_document.dart';
import '../model/glass_material.dart';

final class DocumentCodec {
  const DocumentCodec();

  String encode(VectoryDocument document) {
    final textureIds = <ImageTexture, String>{};
    for (final texture in imageTexturesOfDocument(document)) {
      textureIds.putIfAbsent(texture, () => 'image-${textureIds.length + 1}');
    }
    final resourceBytes = textureIds.keys.fold<int>(
      0,
      (total, texture) => total + texture.bytes.length,
    );
    if (resourceBytes > ImageTexture.maximumDocumentResourceBytes) {
      throw const FormatException('Document image resources exceed 32 MiB');
    }
    return const JsonEncoder.withIndent('  ').convert({
      'formatVersion': VectoryDocument.currentFormatVersion,
      'id': document.id,
      'revision': document.revision,
      if (textureIds.isNotEmpty)
        'resources': {
          for (final entry in textureIds.entries)
            entry.value: _texture(entry.key),
        },
      'artboards': [
        for (final artboard in document.artboards)
          _artboard(artboard, textureIds),
      ],
    });
  }

  VectoryDocument decode(String source) {
    final root = _asMap(jsonDecode(source), r'$');
    final formatVersion = _asInt(root['formatVersion'], r'$.formatVersion');
    if (formatVersion < 1 ||
        formatVersion > VectoryDocument.currentFormatVersion) {
      throw FormatException('Unsupported formatVersion: $formatVersion');
    }

    final resources = _decodeResources(root['resources'], formatVersion);
    final artboardValues = _asList(root['artboards'], r'$.artboards');
    if (artboardValues.isEmpty) {
      throw const FormatException('Document must contain an artboard');
    }

    final artboardIds = <String>{};
    final nodeIds = <String>{};
    final artboards = <Artboard>[];
    for (var index = 0; index < artboardValues.length; index++) {
      final path = '${r'$.artboards'}[$index]';
      final artboard = _decodeArtboard(
        artboardValues[index],
        path,
        nodeIds,
        formatVersion,
        resources,
      );
      if (!artboardIds.add(artboard.id)) {
        throw FormatException('Duplicate artboard id: ${artboard.id}');
      }
      artboards.add(artboard);
    }

    return VectoryDocument(
      id: _nonEmptyString(root['id'], r'$.id'),
      revision: _nonNegativeInt(root['revision'], r'$.revision'),
      artboards: artboards,
    );
  }

  Map<String, Object?> _artboard(
    Artboard artboard,
    Map<ImageTexture, String> textureIds,
  ) => {
    'id': artboard.id,
    'name': artboard.name,
    'size': _size(artboard.size),
    'background': artboard.background.value,
    'nodes': [for (final node in artboard.nodes) _node(node, textureIds)],
  };

  Map<String, Object?> _node(
    DocumentNode node,
    Map<ImageTexture, String> textureIds,
  ) {
    // Preserve legacy single-texture nodes as legacy in the file. Expanding
    // them into an explicit layer on encode changes model equality and makes
    // older documents appear edited immediately after a round trip.
    final nodeLayers = switch (node) {
      RectangleNode() => node.textureLayers,
      ShapeNode() => node.textureLayers,
      TextNode() => node.textureLayers,
      _ => const <ImageTextureLayer>[],
    };
    final legacyTexture = nodeLayers.isEmpty ? textureOf(node) : null;
    final includeBase = switch (node) {
      RectangleNode() => node.includeBaseColor,
      ShapeNode() => node.includeBaseColor,
      TextNode() => node.includeBaseColor,
      _ => false,
    };
    final common = <String, Object?>{
      'id': node.id,
      'name': node.name,
      'position': _point(node.position),
      'size': _size(node.size),
      'visible': node.visible,
      'locked': node.locked,
      if (node.glass case final glass?)
        'glass': {
          'blur': glass.blur,
          'refraction': glass.refraction,
          'thickness': glass.thickness,
          'reflection': glass.reflection,
          'tint': glass.tint.value,
        },
      if (bordersOf(node).isNotEmpty)
        'borders': [
          for (final border in bordersOf(node))
            {
              'color': border.color.value,
              'style': border.style.name,
              'alignment': border.alignment.name,
              'textTarget': border.textTarget.name,
              'density': border.density,
              'dashLength': border.dashLength,
              'gapLength': border.gapLength,
              'cap': border.cap.name,
              if (border.gradient case final gradient?)
                'gradient': {
                  'kind': gradient.kind.name,
                  'angle': gradient.angle,
                  'center': _point(gradient.center),
                  'radius': gradient.radius,
                  'stops': [
                    for (final stop in gradient.stops)
                      {'position': stop.position, 'color': stop.color.value},
                  ],
                },
              if (border.texture case final texture?)
                'textureRef': textureIds[texture],
              if (border.textureLayers.isNotEmpty)
                'textureLayers': [
                  for (final layer in border.textureLayers)
                    _textureLayer(layer, textureIds),
                ],
              if (border.includeBaseColor) 'includeBaseColor': true,
              'widths': {
                for (final side in NodeBorderSide.values)
                  side.name: border.widths.at(side),
              },
            },
        ],
      if (gradientOf(node) case final gradient?)
        'gradient': {
          'kind': gradient.kind.name,
          'angle': gradient.angle,
          'center': _point(gradient.center),
          'radius': gradient.radius,
          'stops': [
            for (final stop in gradient.stops)
              {'position': stop.position, 'color': stop.color.value},
          ],
        },
      if (legacyTexture != null) 'textureRef': textureIds[legacyTexture],
      if (nodeLayers.isNotEmpty)
        'textureLayers': [
          for (final layer in nodeLayers) _textureLayer(layer, textureIds),
        ],
      if (includeBase) 'includeBaseColor': true,
    };
    return switch (node) {
      ShapeNode() => {
        ...common,
        'type': 'shape',
        'shape': node.kind.name,
        'fill': node.fill.value,
        'rotationRadians': node.rotationRadians,
      },
      ImageNode() => {
        ...common,
        'type': 'image',
        'rotationRadians': node.rotationRadians,
        'opacity': node.opacity,
        'imageRef': textureIds[node.image],
      },
      RectangleNode() => {
        ...common,
        'type': 'rectangle',
        'fill': node.fill.value,
        'rotationRadians': node.rotationRadians,
        'cornerRadii': _radii(node.cornerRadii),
      },
      TextNode() => {
        ...common,
        'type': 'text',
        'rotationRadians': node.rotationRadians,
        'text': node.text,
        'color': node.color.value,
        'fontSize': node.fontSize,
        if (node.format case final format?) 'textFormat': _textFormat(format),
      },
      GroupNode() => {
        ...common,
        'type': 'group',
        'children': [
          for (final child in node.children) _node(child, textureIds),
        ],
      },
    };
  }

  Map<String, Object?> _point(Vec2 point) => {'x': point.x, 'y': point.y};

  Map<String, Object?> _size(Size2 size) => {
    'width': size.width,
    'height': size.height,
  };

  Map<String, Object?> _texture(ImageTexture texture) => {
    'mimeType': texture.mimeType,
    'data': base64Encode(texture.bytes),
  };

  Map<String, Object?> _textureLayer(
    ImageTextureLayer layer,
    Map<ImageTexture, String> ids,
  ) => {
    'textureRef': ids[layer.texture],
    'mode': layer.mode.name,
    'scaleMode': layer.scaleMode.name,
    'scale': layer.scale,
    'opacity': layer.opacity,
  };

  List<ImageTextureLayer> _decodeTextureLayers(
    Object? value,
    String path,
    Map<String, ImageTexture> resources,
  ) {
    if (value == null) return const [];
    final entries = _asList(value, path);
    if (entries.length > ImageTextureLayer.maximumLayers) {
      throw FormatException('Too many texture layers at $path');
    }
    return [
      for (var i = 0; i < entries.length; i++)
        (() {
          final p = '$path[$i]';
          final m = _asMap(entries[i], p);
          final mode = TextureFillMode.values
              .where((v) => v.name == m['mode'])
              .firstOrNull;
          final scaleMode = TextureScaleMode.values
              .where((v) => v.name == m['scaleMode'])
              .firstOrNull;
          final texture = _decodeTextureReference(
            m['textureRef'],
            '$p.textureRef',
            resources,
          );
          if (mode == null || scaleMode == null || texture == null) {
            throw FormatException('Invalid texture layer at $p');
          }
          final scale = _finiteDouble(m['scale'], '$p.scale');
          final opacity = _opacity(m['opacity'], '$p.opacity');
          if (scale < .05 || scale > 64) {
            throw FormatException('Texture scale out of range at $p');
          }
          return ImageTextureLayer(
            texture: texture,
            mode: mode,
            scaleMode: scaleMode,
            scale: scale,
            opacity: opacity,
          );
        })(),
    ];
  }

  Map<String, Object?> _radii(CornerRadii radii) => {
    'topLeft': radii.topLeft,
    'topRight': radii.topRight,
    'bottomRight': radii.bottomRight,
    'bottomLeft': radii.bottomLeft,
  };

  Artboard _decodeArtboard(
    Object? value,
    String path,
    Set<String> nodeIds,
    int formatVersion,
    Map<String, ImageTexture> resources,
  ) {
    final map = _asMap(value, path);
    final nodeValues = _asList(map['nodes'], '$path.nodes');
    final nodes = <DocumentNode>[];
    for (var index = 0; index < nodeValues.length; index++) {
      final nodePath = '$path.nodes[$index]';
      final node = _decodeNode(
        nodeValues[index],
        nodePath,
        nodeIds,
        formatVersion,
        resources,
      );
      nodes.add(node);
    }
    return Artboard(
      id: _nonEmptyString(map['id'], '$path.id'),
      name: _asString(map['name'], '$path.name'),
      size: _decodeSize(map['size'], '$path.size'),
      background: _decodeColor(map['background'], '$path.background'),
      nodes: nodes,
    );
  }

  DocumentNode _decodeNode(
    Object? value,
    String path,
    Set<String> nodeIds,
    int formatVersion,
    Map<String, ImageTexture> resources,
  ) {
    final map = _asMap(value, path);
    final type = _nonEmptyString(map['type'], '$path.type');
    if (formatVersion >= 6 &&
        type == 'group' &&
        (map['border'] != null || map['borders'] != null)) {
      throw FormatException('Groups cannot have borders at $path');
    }
    if (map['glass'] != null && (formatVersion < 8 || type == 'group')) {
      throw FormatException('Unsupported glass material at $path');
    }
    if ((map['textureRef'] != null ||
            map['texture'] != null ||
            type == 'image') &&
        formatVersion < 9) {
      throw FormatException('Unsupported image resource at $path');
    }
    final id = _nonEmptyString(map['id'], '$path.id');
    if (!nodeIds.add(id)) {
      throw FormatException('Duplicate node id: $id');
    }
    final name = _asString(map['name'], '$path.name');
    final visible = formatVersion < 3
        ? true
        : _asBool(map['visible'], '$path.visible');
    final locked = formatVersion < 3
        ? false
        : _asBool(map['locked'], '$path.locked');
    final node = switch (type) {
      'shape' when formatVersion >= 4 => ShapeNode(
        id: id,
        name: name,
        visible: visible,
        locked: locked,
        glass: _decodeGlass(map['glass'], '$path.glass'),
        borderStack: _decodeBorders(
          map,
          path,
          formatVersion,
          separate: type != 'shape' || map['shape'] == 'rectangle',
          text: type == 'text',
          resources: resources,
        ),
        gradient: formatVersion >= 5
            ? _decodeGradient(map['gradient'], '$path.gradient')
            : null,
        texture: _decodeTextureReference(
          map['textureRef'] ?? map['texture'],
          '$path.textureRef',
          resources,
        ),
        textureLayers: formatVersion >= 10
            ? _decodeTextureLayers(
                map['textureLayers'],
                '$path.textureLayers',
                resources,
              )
            : const [],
        includeBaseColor:
            formatVersion >= 10 && (map['includeBaseColor'] == true),
        position: _decodePoint(map['position'], '$path.position'),
        size: _decodeSize(map['size'], '$path.size'),
        kind: _decodeShapeKind(map['shape'], '$path.shape'),
        fill: _decodeColor(map['fill'], '$path.fill'),
        rotationRadians: _finiteDouble(
          map['rotationRadians'],
          '$path.rotationRadians',
        ),
      ),
      'rectangle' => RectangleNode(
        id: id,
        name: name,
        visible: visible,
        locked: locked,
        glass: _decodeGlass(map['glass'], '$path.glass'),
        borderStack: _decodeBorders(
          map,
          path,
          formatVersion,
          separate: type != 'shape' || map['shape'] == 'rectangle',
          text: type == 'text',
          resources: resources,
        ),
        gradient: formatVersion >= 5
            ? _decodeGradient(map['gradient'], '$path.gradient')
            : null,
        texture: _decodeTextureReference(
          map['textureRef'] ?? map['texture'],
          '$path.textureRef',
          resources,
        ),
        textureLayers: formatVersion >= 10
            ? _decodeTextureLayers(
                map['textureLayers'],
                '$path.textureLayers',
                resources,
              )
            : const [],
        includeBaseColor:
            formatVersion >= 10 && (map['includeBaseColor'] == true),
        position: _decodePoint(map['position'], '$path.position'),
        size: _decodeSize(map['size'], '$path.size'),
        rotationRadians: formatVersion == 1
            ? 0
            : _finiteDouble(map['rotationRadians'], '$path.rotationRadians'),
        fill: _decodeColor(map['fill'], '$path.fill'),
        cornerRadii: formatVersion == 1
            ? CornerRadii.all(
                _nonNegativeDouble(map['cornerRadius'], '$path.cornerRadius'),
              )
            : _decodeRadii(map['cornerRadii'], '$path.cornerRadii'),
      ),
      'text' => TextNode(
        id: id,
        name: name,
        visible: visible,
        locked: locked,
        glass: _decodeGlass(map['glass'], '$path.glass'),
        borderStack: _decodeBorders(
          map,
          path,
          formatVersion,
          separate: type != 'shape' || map['shape'] == 'rectangle',
          text: type == 'text',
          resources: resources,
        ),
        gradient: formatVersion >= 5
            ? _decodeGradient(map['gradient'], '$path.gradient')
            : null,
        texture: _decodeTextureReference(
          map['textureRef'] ?? map['texture'],
          '$path.textureRef',
          resources,
        ),
        textureLayers: formatVersion >= 10
            ? _decodeTextureLayers(
                map['textureLayers'],
                '$path.textureLayers',
                resources,
              )
            : const [],
        includeBaseColor:
            formatVersion >= 10 && (map['includeBaseColor'] == true),
        position: _decodePoint(map['position'], '$path.position'),
        size: _decodeSize(map['size'], '$path.size'),
        rotationRadians: formatVersion == 1
            ? 0
            : _finiteDouble(map['rotationRadians'], '$path.rotationRadians'),
        text: _asString(map['text'], '$path.text'),
        color: _decodeColor(map['color'], '$path.color'),
        fontSize: _positiveDouble(map['fontSize'], '$path.fontSize'),
        format: formatVersion < 11 || map['textFormat'] == null
            ? null
            : _decodeTextFormat(map['textFormat'], '$path.textFormat'),
      ),
      'group' => GroupNode(
        id: id,
        name: name,
        visible: visible,
        locked: locked,
        children: _decodeChildren(
          map['children'],
          '$path.children',
          nodeIds,
          formatVersion,
          resources,
        ),
      ),
      'image' => ImageNode(
        id: id,
        name: name,
        visible: visible,
        locked: locked,
        position: _decodePoint(map['position'], '$path.position'),
        size: _decodeSize(map['size'], '$path.size'),
        rotationRadians: _finiteDouble(
          map['rotationRadians'],
          '$path.rotationRadians',
        ),
        opacity: _opacity(map['opacity'], '$path.opacity'),
        image:
            _decodeTextureReference(
              map['imageRef'] ?? map['image'],
              '$path.imageRef',
              resources,
            ) ??
            (throw FormatException('Missing image data at $path')),
      ),
      _ => throw FormatException('Unsupported node type at $path: $type'),
    };
    if (node is TextNode && node.format != null && !node.canFormatText) {
      throw FormatException('Incompatible text effects at $path');
    }
    return node;
  }

  ImageTexture? _decodeTexture(Object? value, String path) {
    if (value == null) return null;
    final map = _asMap(value, path);
    final mimeType = _asString(map['mimeType'], '$path.mimeType');
    final encoded = _asString(map['data'], '$path.data');
    if (encoded.length > (ImageTexture.maximumBytes * 4 ~/ 3) + 8) {
      throw FormatException('Image exceeds the size limit at $path');
    }
    try {
      return ImageTexture.fromBytes(base64Decode(encoded), mimeType: mimeType);
    } on ArgumentError {
      throw FormatException('Invalid image data at $path');
    } on FormatException {
      throw FormatException('Invalid image data at $path');
    }
  }

  ImageTexture? _decodeTextureReference(
    Object? value,
    String path,
    Map<String, ImageTexture> resources,
  ) {
    if (value == null) return null;
    if (value is String) {
      final texture = resources[value];
      if (texture == null) {
        throw FormatException('Unknown image resource at $path');
      }
      return texture;
    }
    return _decodeTexture(value, path);
  }

  Map<String, ImageTexture> _decodeResources(Object? value, int version) {
    if (value == null) return const {};
    if (version < 9) {
      throw const FormatException('Resources require format v9');
    }
    final values = _asMap(value, r'$.resources');
    final resources = <String, ImageTexture>{};
    var totalBytes = 0;
    for (final entry in values.entries) {
      if (entry.key.isEmpty) {
        throw const FormatException('Empty image resource ID');
      }
      final texture = _decodeTexture(entry.value, r'$.resources.[id]');
      if (texture == null) {
        throw const FormatException('Empty image resource');
      }
      totalBytes += texture.bytes.length;
      if (totalBytes > ImageTexture.maximumDocumentResourceBytes) {
        throw const FormatException('Document image resources exceed 32 MiB');
      }
      resources[entry.key] = texture;
    }
    return resources;
  }

  double _opacity(Object? value, String path) {
    final opacity = _finiteDouble(value, path);
    if (opacity < 0 || opacity > 1) {
      throw FormatException('$path must be between 0 and 1');
    }
    return opacity;
  }

  GlassMaterial? _decodeGlass(Object? value, String path) {
    if (value == null) return null;
    final map = _asMap(value, path);
    try {
      return GlassMaterial(
        blur: _finiteDouble(map['blur'], '$path.blur'),
        refraction: _finiteDouble(map['refraction'], '$path.refraction'),
        thickness: _finiteDouble(map['thickness'], '$path.thickness'),
        reflection: _finiteDouble(map['reflection'], '$path.reflection'),
        tint: _decodeColor(map['tint'], '$path.tint'),
      );
    } on ArgumentError {
      throw FormatException('Invalid glass material at $path');
    }
  }

  BorderStack _decodeBorders(
    Map<String, dynamic> map,
    String path,
    int version, {
    required bool separate,
    required bool text,
    required Map<String, ImageTexture> resources,
  }) {
    if (version < 6) return const BorderStack.empty();
    if (version == 6) {
      final border = _decodeBorder(
        map['border'],
        '$path.border',
        separate: separate,
      );
      return border == null ? const BorderStack.empty() : BorderStack([border]);
    }
    final values = _asList(map['borders'] ?? const [], '$path.borders');
    if (values.length > BorderStack.maximumBorders) {
      throw FormatException('Too many borders at $path');
    }
    return BorderStack([
      for (var i = 0; i < values.length; i++)
        _decodeBorder(
              values[i],
              '$path.borders[$i]',
              separate: separate,
              text: text,
              modern: true,
              resources: resources,
            ) ??
            (throw FormatException('Null border at $path')),
    ]);
  }

  NodeBorder? _decodeBorder(
    Object? value,
    String path, {
    required bool separate,
    bool text = false,
    bool modern = false,
    Map<String, ImageTexture> resources = const {},
  }) {
    if (value == null) return null;
    final map = _asMap(value, path);
    final widths = _asMap(map['widths'], '$path.widths');
    final styleName = _asString(map['style'], '$path.style');
    final alignmentName = _asString(map['alignment'], '$path.alignment');
    final style = BorderLineStyle.values
        .where((v) => v.name == styleName)
        .firstOrNull;
    final alignment = BorderAlignment.values
        .where((v) => v.name == alignmentName)
        .firstOrNull;
    if (style == null || alignment == null) {
      throw FormatException('Unknown border at $path');
    }
    final target = modern
        ? TextBorderTarget.values
              .where((v) => v.name == map['textTarget'])
              .firstOrNull
        : TextBorderTarget.frame;
    final cap = modern
        ? BorderCap.values.where((v) => v.name == map['cap']).firstOrNull
        : (style == BorderLineStyle.dotted ? BorderCap.round : BorderCap.flat);
    if (target == null || cap == null) {
      throw FormatException('Unknown border pattern at $path');
    }
    try {
      final border = NodeBorder(
        gradient: modern
            ? _decodeGradient(map['gradient'], '$path.gradient')
            : null,
        texture: modern
            ? _decodeTextureReference(
                map['textureRef'] ?? map['texture'],
                '$path.textureRef',
                resources,
              )
            : null,
        textureLayers: modern
            ? _decodeTextureLayers(
                map['textureLayers'],
                '$path.textureLayers',
                resources,
              )
            : const [],
        includeBaseColor: modern && map['includeBaseColor'] == true,
        textTarget: target,
        cap: cap,
        density: modern ? _finiteDouble(map['density'], '$path.density') : 1,
        dashLength: modern
            ? _finiteDouble(map['dashLength'], '$path.dashLength')
            : 3,
        gapLength: modern
            ? _finiteDouble(map['gapLength'], '$path.gapLength')
            : 2,
        color: _decodeColor(map['color'], '$path.color'),
        style: style,
        alignment: alignment,
        widths: BorderWidths(
          top: _finiteDouble(widths['top'], '$path.widths.top'),
          right: _finiteDouble(widths['right'], '$path.widths.right'),
          bottom: _finiteDouble(widths['bottom'], '$path.widths.bottom'),
          left: _finiteDouble(widths['left'], '$path.widths.left'),
        ),
      );
      if ((!separate ||
              (text && border.textTarget == TextBorderTarget.glyphs)) &&
          !border.widths.isUniform) {
        throw FormatException('Non-uniform contour border at $path');
      }
      return border;
    } on ArgumentError {
      throw FormatException('Invalid border at $path');
    }
  }

  FillGradient? _decodeGradient(Object? value, String path) {
    if (value == null) return null;
    final map = _asMap(value, path);
    final name = _asString(map['kind'], '$path.kind');
    final kind = GradientKind.values
        .where((kind) => kind.name == name)
        .firstOrNull;
    if (kind == null) throw FormatException('Unknown gradient at $path');
    final values = _asList(map['stops'], '$path.stops');
    if (values.length < 2 || values.length > 32) {
      throw FormatException('Invalid stop count at $path');
    }
    try {
      return FillGradient(
        kind: kind,
        angle: _finiteDouble(map['angle'], '$path.angle'),
        center: _decodePoint(map['center'], '$path.center'),
        radius: _finiteDouble(map['radius'], '$path.radius'),
        stops: [
          for (var i = 0; i < values.length; i++)
            GradientStop(
              _finiteDouble(
                _asMap(values[i], '$path.stops[$i]')['position'],
                '$path.stops[$i].position',
              ),
              _decodeColor(
                _asMap(values[i], '$path.stops[$i]')['color'],
                '$path.stops[$i].color',
              ),
            ),
        ],
      );
    } on ArgumentError {
      throw FormatException('Invalid gradient at $path');
    }
  }

  ShapeKind _decodeShapeKind(Object? value, String path) {
    final name = _asString(value, path);
    return ShapeKind.values.firstWhere(
      (kind) => kind.name == name,
      orElse: () => throw FormatException('Unknown shape at $path: $name'),
    );
  }

  List<DocumentNode> _decodeChildren(
    Object? value,
    String path,
    Set<String> nodeIds,
    int formatVersion,
    Map<String, ImageTexture> resources,
  ) {
    final values = _asList(value, path);
    return [
      for (var index = 0; index < values.length; index++)
        _decodeNode(
          values[index],
          '$path[$index]',
          nodeIds,
          formatVersion,
          resources,
        ),
    ];
  }

  Vec2 _decodePoint(Object? value, String path) {
    final map = _asMap(value, path);
    return Vec2(
      _finiteDouble(map['x'], '$path.x'),
      _finiteDouble(map['y'], '$path.y'),
    );
  }

  Size2 _decodeSize(Object? value, String path) {
    final map = _asMap(value, path);
    return Size2(
      _positiveDouble(map['width'], '$path.width'),
      _positiveDouble(map['height'], '$path.height'),
    );
  }

  CornerRadii _decodeRadii(Object? value, String path) {
    final map = _asMap(value, path);
    return CornerRadii(
      topLeft: _nonNegativeDouble(map['topLeft'], '$path.topLeft'),
      topRight: _nonNegativeDouble(map['topRight'], '$path.topRight'),
      bottomRight: _nonNegativeDouble(map['bottomRight'], '$path.bottomRight'),
      bottomLeft: _nonNegativeDouble(map['bottomLeft'], '$path.bottomLeft'),
    );
  }

  ArgbColor _decodeColor(Object? value, String path) {
    final color = _asInt(value, path);
    if (color < 0 || color > 0xffffffff) {
      throw FormatException('$path must be a 32-bit ARGB value');
    }
    return ArgbColor(color);
  }
}

const _textStyleClipboardPrefix = 'Vectory text style v1\n';

String encodeTextStyle(TextNode node) =>
    '$_textStyleClipboardPrefix${jsonEncode({'fontSize': node.fontSize, if (node.format case final format?) 'textFormat': _textFormat(format)})}';

({double fontSize, TextBlockFormat? format}) decodeTextStyle(String source) {
  if (!source.startsWith(_textStyleClipboardPrefix) || source.length > 4096) {
    throw const FormatException('Invalid Vectory text style');
  }
  final map = _asMap(
    jsonDecode(source.substring(_textStyleClipboardPrefix.length)),
    'style',
  );
  return (
    fontSize: _positiveDouble(map['fontSize'], 'style.fontSize'),
    format: map['textFormat'] == null
        ? null
        : _decodeTextFormat(map['textFormat'], 'style.textFormat'),
  );
}

Map<String, Object?> _asMap(Object? value, String path) {
  if (value is! Map<String, Object?>) {
    throw FormatException('$path must be an object');
  }
  return value;
}

Map<String, Object> _textFormat(TextBlockFormat format) => {
  'alignment': format.alignment.name,
  'verticalAlignment': format.verticalAlignment.name,
  'overflow': format.overflow.name,
  'list': format.list.name,
  'weight': format.weight,
  'italic': format.italic,
  'lineHeight': format.lineHeight,
  'tracking': format.tracking,
  'padding': format.padding,
  'indent': format.indent,
  'paragraphSpacing': format.paragraphSpacing,
  'underline': format.underline,
  'strikeThrough': format.strikeThrough,
  'kerning': format.kerning,
  'ligatures': format.ligatures,
  'tabularNumbers': format.tabularNumbers,
  'stylisticAlternates': format.stylisticAlternates,
  'decoration': format.decoration.name,
  'decorationThickness': format.decorationThickness,
  'script': format.script.name,
  'opticalSize': format.opticalSize,
};

TextBlockFormat _decodeTextFormat(Object? value, String path) {
  final map = _asMap(value, path);
  T option<T extends Enum>(List<T> values, String key) =>
      values.asNameMap()[_asString(map[key], '$path.$key')] ??
      (throw FormatException('Invalid option at $path.$key'));

  final format = TextBlockFormat(
    alignment: option(TextBlockAlignment.values, 'alignment'),
    verticalAlignment: option(
      TextBlockVerticalAlignment.values,
      'verticalAlignment',
    ),
    overflow: option(TextBlockOverflow.values, 'overflow'),
    list: option(TextBlockList.values, 'list'),
    weight: _asInt(map['weight'], '$path.weight'),
    italic: _asBool(map['italic'], '$path.italic'),
    lineHeight: _finiteDouble(map['lineHeight'], '$path.lineHeight'),
    tracking: _finiteDouble(map['tracking'], '$path.tracking'),
    padding: _finiteDouble(map['padding'], '$path.padding'),
    indent: _finiteDouble(map['indent'], '$path.indent'),
    paragraphSpacing: _finiteDouble(
      map['paragraphSpacing'],
      '$path.paragraphSpacing',
    ),
    underline: _asBool(map['underline'], '$path.underline'),
    strikeThrough: _asBool(map['strikeThrough'], '$path.strikeThrough'),
    kerning: _asBool(map['kerning'], '$path.kerning'),
    ligatures: _asBool(map['ligatures'], '$path.ligatures'),
    tabularNumbers: _asBool(map['tabularNumbers'], '$path.tabularNumbers'),
    stylisticAlternates: _asBool(
      map['stylisticAlternates'],
      '$path.stylisticAlternates',
    ),
    decoration: option(TextBlockDecoration.values, 'decoration'),
    decorationThickness: _finiteDouble(
      map['decorationThickness'],
      '$path.decorationThickness',
    ),
    script: option(TextBlockScript.values, 'script'),
    opticalSize: _finiteDouble(map['opticalSize'], '$path.opticalSize'),
  );
  if (!format.isValid) throw FormatException('Invalid text format at $path');
  return format;
}

bool _asBool(Object? value, String path) {
  if (value is! bool) throw FormatException('$path must be a boolean');
  return value;
}

List<Object?> _asList(Object? value, String path) {
  if (value is! List<Object?>) {
    throw FormatException('$path must be an array');
  }
  return value;
}

String _asString(Object? value, String path) {
  if (value is! String) {
    throw FormatException('$path must be a string');
  }
  return value;
}

String _nonEmptyString(Object? value, String path) {
  final result = _asString(value, path);
  if (result.trim().isEmpty) {
    throw FormatException('$path must not be empty');
  }
  return result;
}

int _asInt(Object? value, String path) {
  if (value is! int) {
    throw FormatException('$path must be an integer');
  }
  return value;
}

int _nonNegativeInt(Object? value, String path) {
  final result = _asInt(value, path);
  if (result < 0) {
    throw FormatException('$path must be non-negative');
  }
  return result;
}

double _finiteDouble(Object? value, String path) {
  if (value is! num) {
    throw FormatException('$path must be a number');
  }
  final result = value.toDouble();
  if (!result.isFinite) {
    throw FormatException('$path must be finite');
  }
  return result;
}

double _nonNegativeDouble(Object? value, String path) {
  final result = _finiteDouble(value, path);
  if (result < 0) {
    throw FormatException('$path must be non-negative');
  }
  return result;
}

double _positiveDouble(Object? value, String path) {
  final result = _finiteDouble(value, path);
  if (result <= 0) {
    throw FormatException('$path must be positive');
  }
  return result;
}
