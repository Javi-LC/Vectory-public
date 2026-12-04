import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/commands/command_history.dart';
import '../core/commands/document_command.dart';
import '../core/export/document_export.dart';
import '../core/model/vectory_document.dart';
import '../core/model/glass_material.dart';
import '../core/persistence/document_codec.dart';
import '../core/persistence/document_store.dart';
import '../core/workspace/workspace_catalog.dart';
import 'snapping/snap_engine.dart';
import 'transform_handle.dart';

enum PersistencePhase {
  unavailable,
  idle,
  saving,
  loading,
  saved,
  recovered,
  empty,
  confirmationRequired,
  failed,
}

enum ExportPhase { unavailable, idle, exporting, completed, failed }

enum RecoveryPhase { unavailable, idle, saving, saved, recovered, failed }

enum CanvasAlignment { left, centerX, right, top, centerY, bottom }

enum _PropertyEdit { color, opacity, border, glass, cornerRadius, geometry }

final class EditorController extends ChangeNotifier {
  EditorController({
    VectoryDocument? initialDocument,
    DocumentStore? documentStore,
    DocumentExportService? exportService,
    this.nodeIdGenerator,
  }) : _document = initialDocument ?? VectoryDocument.sample(),
       _documentStore = documentStore,
       _exportService = exportService,
       _persistencePhase = documentStore == null
           ? PersistencePhase.unavailable
           : PersistencePhase.idle,
       _persistenceMessage = documentStore == null
           ? 'Persistencia local no disponible'
           : 'Listo para guardar',
       _exportPhase = exportService == null
           ? ExportPhase.unavailable
           : ExportPhase.idle,
       _exportMessage = exportService == null
           ? 'Exportación no disponible'
           : 'Listo para exportar';

  final CommandHistory _history = CommandHistory();
  final DocumentCodec _codec = const DocumentCodec();
  final DocumentStore? _documentStore;
  final DocumentExportService? _exportService;
  final String Function()? nodeIdGenerator;

  WorkspaceCatalogStore? get workspaceCatalogStore =>
      _documentStore is WorkspaceCatalogStore
      ? _documentStore as WorkspaceCatalogStore
      : null;

  VectoryDocument _document;
  String? _selectedNodeId;
  final Set<String> _selectedNodeIds = {};
  PersistencePhase _persistencePhase;
  String _persistenceMessage;
  ExportPhase _exportPhase;
  String _exportMessage;
  int? _savedRevision;
  VectoryDocument? _dragStartDocument;
  Vec2? _dragStartPointer;
  Vec2? _dragStartNodePosition;
  VectoryDocument? _transformStartDocument;
  VectoryDocument? _propertyStartDocument;
  DocumentNode? _propertyStartNode;
  _PropertyEdit? _propertyEdit;
  DocumentNode? _transformStartNode;
  Vec2? _transformStartPointer;
  TransformHandle? _transformHandle;
  double _transformZoom = 1;
  SnapSession? _snapSession;
  List<SnapGuide> _snapGuides = const [];
  int _nextNodeSequence = 1;
  bool _disposed = false;
  final Set<String> _aspectRatioLockedNodeIds = {};
  bool _recoveryReady = false;
  bool _writingRecovery = false;
  VectoryDocument? _recoverySnapshot;
  RecoveryPhase _recoveryPhase = RecoveryPhase.idle;
  String _recoveryMessage =
      'El borrador automático protege los cambios entre guardados';

  @override
  void dispose() {
    _disposed = true;
    _clearDragState();
    super.dispose();
  }

  VectoryDocument get document => _document;
  String? get selectedNodeId => _selectedNodeId;
  Set<String> get selectedNodeIds => Set.unmodifiable(_selectedNodeIds);
  DocumentNode? get selectedNode =>
      _selectedNodeId == null ? null : _document.nodeById(_selectedNodeId!);
  bool get canEditSelectedNode =>
      _selectedNodeId != null &&
      _document.activeArtboard.layerStateOf(_selectedNodeId!) ==
          (visible: true, locked: false);
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;
  bool get lockAspectRatio =>
      _selectedNodeId != null &&
      _aspectRatioLockedNodeIds.contains(_selectedNodeId);

  void setLockAspectRatio(bool value) {
    final nodeId = _selectedNodeId;
    if (nodeId == null || lockAspectRatio == value) return;
    if (value) {
      _aspectRatioLockedNodeIds.add(nodeId);
    } else {
      _aspectRatioLockedNodeIds.remove(nodeId);
    }
    notifyListeners();
  }

  bool get isDragging =>
      _dragStartDocument != null ||
      _transformStartDocument != null ||
      _propertyStartDocument != null;
  bool get isEditingColor => _propertyEdit == _PropertyEdit.color;
  bool get isEditingBorder => _propertyEdit == _PropertyEdit.border;
  bool get isEditingGlass => _propertyEdit == _PropertyEdit.glass;
  bool get isEditingGeometry => _propertyEdit == _PropertyEdit.geometry;
  bool get isEditingCornerRadius => _propertyEdit == _PropertyEdit.cornerRadius;
  bool get isEditingAppearance =>
      isEditingColor || isEditingBorder || isEditingGlass;
  List<SnapGuide> get snapGuides => _snapGuides;
  bool get persistenceAvailable => _documentStore != null;
  bool get exportAvailable => _exportService != null;
  bool get hasUnsavedChanges => _savedRevision != _document.revision;
  bool get recoveryAvailable =>
      _documentStore is DocumentRecoveryStore && _recoveryReady;
  RecoveryPhase get recoveryPhase =>
      recoveryAvailable ? _recoveryPhase : RecoveryPhase.unavailable;
  String get recoveryMessage => _recoveryMessage;
  VectoryDocument get committedDocument =>
      _propertyStartDocument ??
      _transformStartDocument ??
      _dragStartDocument ??
      _document;
  bool get needsRecovery =>
      recoveryAvailable &&
      _savedRevision != committedDocument.revision &&
      _recoverySnapshot != committedDocument;
  PersistencePhase get persistencePhase => _persistencePhase;
  String get persistenceMessage => _persistenceMessage;
  ExportPhase get exportPhase => _exportPhase;
  String get exportMessage => _exportMessage;
  bool get isPersistenceBusy =>
      _persistencePhase == PersistencePhase.saving ||
      _persistencePhase == PersistencePhase.loading;
  bool get isExportBusy => _exportPhase == ExportPhase.exporting;
  bool get isBusy => isPersistenceBusy || isExportBusy;

  EditorController createSibling(VectoryDocument document) => EditorController(
    initialDocument: document,
    documentStore: _documentStore is DocumentStoreFamily
        ? (_documentStore as DocumentStoreFamily).forDocument(document.id)
        : null,
    exportService: _exportService,
  ).._recoveryReady = true;

  Future<List<EditorController>> loadWorkspaceProjects() async {
    if (_disposed) return [];
    final catalog = _documentStore;
    if (catalog is! DocumentStoreCatalog) return [];
    final projects = await (catalog as DocumentStoreCatalog).loadProjects();
    if (_disposed) return [];
    return [
      for (final stored in projects)
        createSibling(stored.document)
          .._savedRevision = stored.source == StoredDocumentSource.recovery
              ? stored.lastSavedRevision
              : stored.document.revision
          .._recoverySnapshot = stored.document
          .._recoveryPhase = stored.wasRecovered
              ? RecoveryPhase.recovered
              : RecoveryPhase.idle
          .._recoveryMessage = stored.source == StoredDocumentSource.recovery
              ? 'Borrador automático recuperado. Guarda para confirmar los cambios.'
              : stored.wasRecovered
              ? 'Proyecto recuperado desde una copia de respaldo.'
              : 'El borrador automático protege los cambios entre guardados',
    ];
  }

  void selectNode(String? nodeId) {
    if (nodeId != null && _document.nodeById(nodeId) == null) {
      throw StateError('Unknown node: $nodeId');
    }
    if (_selectedNodeId == nodeId &&
        _selectedNodeIds.length == (nodeId == null ? 0 : 1)) {
      return;
    }
    cancelDrag(notify: false);
    _selectedNodeId = nodeId;
    _selectedNodeIds
      ..clear()
      ..addAll(nodeId == null ? const [] : [nodeId]);
    notifyListeners();
  }

  void toggleNodeSelection(String nodeId) {
    if (_document.nodeById(nodeId) == null) {
      throw StateError('Unknown node: $nodeId');
    }
    cancelDrag(notify: false);
    if (!_selectedNodeIds.add(nodeId)) {
      _selectedNodeIds.remove(nodeId);
      if (_selectedNodeId == nodeId) {
        _selectedNodeId = _selectedNodeIds.isEmpty
            ? null
            : _selectedNodeIds.last;
      }
    } else {
      _selectedNodeId = nodeId;
    }
    notifyListeners();
  }

  void selectNodes(Iterable<String> nodeIds) {
    final valid = nodeIds.where((id) => _document.nodeById(id) != null).toSet();
    cancelDrag(notify: false);
    _selectedNodeIds
      ..clear()
      ..addAll(valid);
    _selectedNodeId = valid.isEmpty ? null : valid.last;
    notifyListeners();
  }

  bool get canGroupSelection {
    if (_selectedNodeIds.length < 2 || isDragging) return false;
    final locations = _selectedNodeIds.map(_document.locateNode).toList();
    if (locations.any((location) => location == null)) return false;
    final first = locations.first!;
    return locations.asMap().entries.every((entry) {
      final location = entry.value!;
      final nodeId = _selectedNodeIds.elementAt(entry.key);
      return location.artboardId == first.artboardId &&
          location.parentNodeId == first.parentNodeId &&
          _document.activeArtboard.layerStateOf(nodeId)?.locked == false;
    });
  }

  bool get canMoveSelection =>
      !isDragging &&
      _selectionRoots.isNotEmpty &&
      _selectionRoots.every((node) => !_isLayerLocked(node.id));

  bool get canAlignSelection => canMoveSelection;

  bool get canDistributeSelection =>
      canMoveSelection && _selectionRoots.length >= 3;

  bool get canDeleteSelection => canMoveSelection;

  List<DocumentNode> get _selectionRoots {
    final selected = _selectedNodeIds;
    return [
      for (final id in selected)
        if (_document.nodeById(id) case final node?)
          if (!_hasSelectedAncestor(id, selected)) node,
    ];
  }

  bool _hasSelectedAncestor(String nodeId, Set<String> selected) {
    var parentId = _document.locateNode(nodeId)?.parentNodeId;
    while (parentId != null) {
      if (selected.contains(parentId)) return true;
      parentId = _document.locateNode(parentId)?.parentNodeId;
    }
    return false;
  }

  /// Captures selected roots as immutable document data for an app-level
  /// clipboard. Embedded image and texture bytes remain attached to nodes.
  List<DocumentNode> copySelection() {
    final selectedRoots = _selectionRoots.map((node) => node.id).toSet();
    final ordered = <DocumentNode>[];
    void visit(List<DocumentNode> nodes) {
      for (final node in nodes) {
        if (selectedRoots.contains(node.id)) ordered.add(node);
        if (node case final GroupNode group) visit(group.children);
      }
    }

    visit(_document.activeArtboard.nodes);
    return List.unmodifiable(ordered);
  }

  bool nudgeSelection({required double x, required double y}) {
    if (!canMoveSelection || !x.isFinite || !y.isFinite || (x == 0 && y == 0)) {
      return false;
    }
    final roots = _selectionRoots;
    final command = ReplaceNodesCommand(
      label: 'Mover selección',
      replacements: [
        for (final node in roots)
          (node, node.movedTo(node.position + Vec2(x, y))),
      ],
    );
    _document = _history.execute(_document, command);
    notifyListeners();
    return true;
  }

  bool deleteSelection() {
    cancelDrag(notify: false);
    if (!canDeleteSelection) return false;
    final roots = _selectionRoots;
    final locations =
        [for (final node in roots) (node, _document.locateNode(node.id)!)]
          ..sort((a, b) {
            final parentOrder = (a.$2.parentNodeId ?? '').compareTo(
              b.$2.parentNodeId ?? '',
            );
            return parentOrder != 0
                ? parentOrder
                : b.$2.index.compareTo(a.$2.index);
          });
    _document = _history.execute(
      _document,
      CompositeDocumentCommand(
        label: 'Eliminar selección',
        commands: [
          for (final entry in locations)
            RemoveNodeCommand(
              artboardId: entry.$2.artboardId,
              node: entry.$1,
              parentNodeId: entry.$2.parentNodeId,
              index: entry.$2.index,
            ),
        ],
      ),
    );
    _selectedNodeId = null;
    _selectedNodeIds.clear();
    notifyListeners();
    return true;
  }

  /// Inserts clipboard nodes with fresh identities while sharing immutable
  /// resource payloads. This avoids serializing potentially large image bytes
  /// on the UI thread.
  bool pasteNodes(List<DocumentNode> nodes, {Vec2? center}) {
    if (isDragging || nodes.isEmpty) return false;
    try {
      if (center != null && (!center.x.isFinite || !center.y.isFinite)) {
        return false;
      }
      final artboard = _document.activeArtboard;
      final snapshot = VectoryDocument(
        id: 'clipboard-document',
        revision: 0,
        artboards: [
          Artboard(
            id: 'clipboard-artboard',
            name: artboard.name,
            size: artboard.size,
            background: artboard.background,
            nodes: nodes,
          ),
        ],
      );
      final resources = <ImageTexture>{
        ...imageTexturesOfDocument(_document),
        ...imageTexturesOfDocument(snapshot),
      };
      final resourceBytes = resources.fold<int>(
        0,
        (total, texture) => total + texture.bytes.length,
      );
      if (resourceBytes > ImageTexture.maximumDocumentResourceBytes) {
        return false;
      }
      final reservedIds = <String>{};
      String freshId() {
        final id = _createUniqueNodeId('paste', reserved: reservedIds);
        reservedIds.add(id);
        return id;
      }

      DocumentNode cloneWithFreshIds(DocumentNode node) => switch (node) {
        ImageNode() => node.copyWith(id: freshId()),
        ShapeNode() => node.copyWith(id: freshId()),
        RectangleNode() => node.copyWith(id: freshId()),
        TextNode() => node.copyWith(id: freshId()),
        GroupNode() => node.copyWith(
          id: freshId(),
          children: node.children.map(cloneWithFreshIds).toList(),
        ),
      };

      final cloned = nodes.map(cloneWithFreshIds).toList();
      final bounds = cloned.map((node) => node.worldBounds).toList();
      final left = bounds.map((bound) => bound.left).reduce(math.min);
      final top = bounds.map((bound) => bound.top).reduce(math.min);
      final right = bounds.map((bound) => bound.right).reduce(math.max);
      final bottom = bounds.map((bound) => bound.bottom).reduce(math.max);
      final offset = center == null
          ? const Vec2(20, 20)
          : center - Vec2((left + right) / 2, (top + bottom) / 2);
      final pasted = [
        for (final node in cloned) node.movedTo(node.position + offset),
      ];
      _document = _history.execute(
        _document,
        CompositeDocumentCommand(
          label: 'Pegar objetos',
          commands: [
            for (var index = 0; index < pasted.length; index++)
              AddNodeCommand(
                artboardId: artboard.id,
                node: pasted[index],
                index: artboard.nodes.length + index,
              ),
          ],
        ),
      );
      _selectedNodeIds
        ..clear()
        ..addAll(pasted.map((node) => node.id));
      _selectedNodeId = pasted.last.id;
      notifyListeners();
      return true;
    } on FormatException {
      return false;
    } on StateError {
      return false;
    }
  }

  bool groupSelection() {
    if (!canGroupSelection) return false;
    final selectedIds = _selectedNodeIds.toList()
      ..sort(
        (a, b) => _document
            .locateNode(a)!
            .index
            .compareTo(_document.locateNode(b)!.index),
      );
    final locations = selectedIds
        .map((nodeId) => _document.locateNode(nodeId)!)
        .toList();
    final parentNodeId = locations.first.parentNodeId;
    final children = [
      for (final nodeId in selectedIds) _document.nodeById(nodeId)!,
    ];
    final groupCount =
        _countNodes<GroupNode>(_document.activeArtboard.nodes) + 1;
    final group = GroupNode(
      id: _createUniqueNodeId('group'),
      name: 'Grupo $groupCount',
      children: children,
    );
    _document = _history.execute(
      _document,
      GroupNodesCommand(
        artboardId: locations.first.artboardId,
        group: group,
        parentNodeId: parentNodeId,
        originalIndexes: {
          for (var index = 0; index < selectedIds.length; index++)
            selectedIds[index]: locations[index].index,
        },
      ),
    );
    _selectedNodeIds
      ..clear()
      ..add(group.id);
    _selectedNodeId = group.id;
    notifyListeners();
    return true;
  }

  void addRectangle() {
    final artboard = _document.activeArtboard;
    final count = artboard.nodes.whereType<RectangleNode>().length + 1;
    final position = _nextCreationPosition();
    final node = RectangleNode(
      id: _createUniqueNodeId('rectangle'),
      name: 'Rectángulo $count',
      position: position,
      size: const Size2(180, 120),
      fill: const ArgbColor(0xfff97316),
      cornerRadii: const CornerRadii.all(18),
    );
    _addNode(node);
  }

  void addShape(ShapeKind kind) {
    if (kind == ShapeKind.rectangle) {
      addRectangle();
      return;
    }
    final label = switch (kind) {
      ShapeKind.ellipse => 'Elipse',
      ShapeKind.triangle => 'Triángulo',
      ShapeKind.star => 'Estrella',
      _ => 'Rectángulo',
    };
    final count = _countNodes<ShapeNode>(_document.activeArtboard.nodes) + 1;
    _addNode(
      ShapeNode(
        id: _createUniqueNodeId(kind.name),
        name: '$label $count',
        position: _nextCreationPosition(),
        size: const Size2(160, 160),
        kind: kind,
        fill: const ArgbColor(0xfff97316),
      ),
    );
  }

  bool canEmbedImage(ImageTexture image, {ImageTexture? replacing}) {
    final resources = <ImageTexture>{image};
    var skipReplacement = replacing != null;
    for (final texture in imageTexturesOfDocument(_document)) {
      if (skipReplacement && texture == replacing) {
        skipReplacement = false;
        continue;
      }
      resources.add(texture);
    }
    final bytes = resources.fold<int>(
      0,
      (total, asset) => total + asset.bytes.length,
    );
    return bytes <= ImageTexture.maximumDocumentResourceBytes;
  }

  void addImage(
    ImageTexture image,
    Size2 originalSize,
    String name, {
    Vec2? center,
  }) {
    if (_disposed) return;
    if (!canEmbedImage(image)) {
      throw const FormatException(
        'El proyecto supera el límite de 32 MB de imágenes.',
      );
    }
    final board = _document.activeArtboard;
    final scale = math.min(
      1.0,
      math.min(
        board.size.width * .6 / originalSize.width,
        board.size.height * .6 / originalSize.height,
      ),
    );
    final size = Size2(originalSize.width * scale, originalSize.height * scale);
    final position = center == null
        ? _nextCreationPosition()
        : Vec2(
            (center.x - size.width / 2).clamp(
              0.0,
              board.size.width - size.width,
            ),
            (center.y - size.height / 2).clamp(
              0.0,
              board.size.height - size.height,
            ),
          );
    _addNode(
      ImageNode(
        id: _createUniqueNodeId('image'),
        name: name.trim().isEmpty ? 'Imagen' : name,
        position: position,
        size: size,
        image: image,
      ),
    );
  }

  void addText() {
    final artboard = _document.activeArtboard;
    final count = artboard.nodes.whereType<TextNode>().length + 1;
    final position = _nextCreationPosition();
    final node = TextNode(
      id: _createUniqueNodeId('text'),
      name: 'Texto $count',
      position: position,
      size: const Size2(220, 54),
      text: 'Nuevo texto',
      color: const ArgbColor(0xff171923),
      fontSize: 32,
    );
    _addNode(node);
  }

  void addGroup() {
    final count = _countNodes<GroupNode>(_document.activeArtboard.nodes) + 1;
    _addNode(
      GroupNode(
        id: _createUniqueNodeId('group'),
        name: 'Grupo $count',
        children: const [],
      ),
    );
  }

  void deleteSelectedNode() {
    cancelDrag(notify: false);
    final node = selectedNode;
    if (node == null || _isLayerLocked(node.id)) {
      return;
    }
    final location = _document.locateNode(node.id);
    if (location == null) {
      throw StateError(
        'Selected node is outside the active artboard: ${node.id}',
      );
    }
    _document = _history.execute(
      _document,
      RemoveNodeCommand(
        artboardId: location.artboardId,
        node: node,
        parentNodeId: location.parentNodeId,
        index: location.index,
      ),
    );
    _selectedNodeId = null;
    _selectedNodeIds.clear();
    notifyListeners();
  }

  bool setNodeVisible(String nodeId, bool visible) =>
      _updateLayerState(nodeId, visible: visible);

  bool setNodeLocked(String nodeId, bool locked) =>
      _updateLayerState(nodeId, locked: locked);

  bool _updateLayerState(String nodeId, {bool? visible, bool? locked}) {
    if (isDragging) return false;
    final node = _document.nodeById(nodeId);
    if (node == null) return false;
    final replacement = node.withLayerState(visible: visible, locked: locked);
    if (node == replacement) return true;
    _document = _history.execute(
      _document,
      ReplaceNodeCommand(
        before: node,
        after: replacement,
        label: visible != null
            ? (visible ? 'Mostrar capa' : 'Ocultar capa')
            : (locked! ? 'Bloquear capa' : 'Desbloquear capa'),
      ),
    );
    notifyListeners();
    return true;
  }

  bool _isLayerLocked(String nodeId) =>
      _document.activeArtboard.layerStateOf(nodeId)?.locked != false;

  bool updateSelectedPosition({double? x, double? y}) {
    final node = selectedNode;
    if (node == null ||
        node is GroupNode ||
        (x != null && !x.isFinite) ||
        (y != null && !y.isFinite)) {
      return false;
    }
    return _replaceSelectedNode(
      node.movedTo(Vec2(x ?? node.position.x, y ?? node.position.y)),
      label: 'Cambiar posición',
      previewGeometry: true,
    );
  }

  bool nudgeSelected({required double x, required double y}) {
    final node = selectedNode;
    if (node == null || !x.isFinite || !y.isFinite) return false;
    return updateSelectedPosition(
      x: node.position.x + x,
      y: node.position.y + y,
    );
  }

  /// Aligns the visible bounds, including rotation, to the active artboard.
  bool alignSelectedToCanvas(CanvasAlignment alignment) =>
      _alignRoots(alignment, (node) {
        final canvas = _document.activeArtboard.size;
        return NodeBounds(0, 0, canvas.width, canvas.height);
      });

  bool alignSelected(
    CanvasAlignment alignment, {
    bool relativeToParent = false,
  }) {
    final node = selectedNode;
    if (node == null) return false;
    if (_selectionRoots.length > 1) {
      final bounds = _selectionBounds(_selectionRoots);
      if (relativeToParent) {
        return _alignRoots(alignment, (selected) {
          final parentId = _document.locateNode(selected.id)?.parentNodeId;
          return parentId == null
              ? _artboardBounds()
              : _document.nodeById(parentId)?.worldBounds ?? _artboardBounds();
        });
      }
      return _alignRoots(alignment, (_) => bounds);
    }
    if (node is GroupNode) return false;
    final bounds = node.worldBounds;
    final parentId = relativeToParent
        ? _document.locateNode(node.id)?.parentNodeId
        : null;
    final reference = parentId == null
        ? _artboardBounds()
        : _document.nodeById(parentId)?.worldBounds ?? _artboardBounds();
    final offset = switch (alignment) {
      CanvasAlignment.left => Vec2(reference.left - bounds.left, 0),
      CanvasAlignment.centerX => Vec2(
        reference.left + (reference.width - bounds.width) / 2 - bounds.left,
        0,
      ),
      CanvasAlignment.right => Vec2(reference.right - bounds.right, 0),
      CanvasAlignment.top => Vec2(0, reference.top - bounds.top),
      CanvasAlignment.centerY => Vec2(
        0,
        reference.top + (reference.height - bounds.height) / 2 - bounds.top,
      ),
      CanvasAlignment.bottom => Vec2(0, reference.bottom - bounds.bottom),
    };
    return nudgeSelected(x: offset.x, y: offset.y);
  }

  bool _alignRoots(
    CanvasAlignment alignment,
    NodeBounds Function(DocumentNode) referenceFor,
  ) {
    if (!canMoveSelection) return false;
    final roots = _selectionRoots;
    final replacements = <(DocumentNode, DocumentNode)>[];
    for (final node in roots) {
      final bounds = node.worldBounds;
      final reference = referenceFor(node);
      final offset = switch (alignment) {
        CanvasAlignment.left => Vec2(reference.left - bounds.left, 0),
        CanvasAlignment.centerX => Vec2(
          reference.left + (reference.width - bounds.width) / 2 - bounds.left,
          0,
        ),
        CanvasAlignment.right => Vec2(reference.right - bounds.right, 0),
        CanvasAlignment.top => Vec2(0, reference.top - bounds.top),
        CanvasAlignment.centerY => Vec2(
          0,
          reference.top + (reference.height - bounds.height) / 2 - bounds.top,
        ),
        CanvasAlignment.bottom => Vec2(0, reference.bottom - bounds.bottom),
      };
      replacements.add((node, node.movedTo(node.position + offset)));
    }
    return _replaceRoots(replacements, 'Alinear selección');
  }

  /// Evenly spaces the selected root nodes between their current outer edges.
  bool distributeSelected({required bool horizontally}) {
    if (!canDistributeSelection) return false;
    final roots = _selectionRoots.toList()
      ..sort((a, b) {
        final aBounds = a.worldBounds;
        final bBounds = b.worldBounds;
        return horizontally
            ? aBounds.left.compareTo(bBounds.left)
            : aBounds.top.compareTo(bBounds.top);
      });
    final firstBounds = roots.first.worldBounds;
    final lastBounds = roots.last.worldBounds;
    final outerStart = horizontally ? firstBounds.left : firstBounds.top;
    final outerEnd = horizontally ? lastBounds.right : lastBounds.bottom;
    final occupied = roots.fold<double>(
      0,
      (sum, node) =>
          sum +
          (horizontally ? node.worldBounds.width : node.worldBounds.height),
    );
    final gap = (outerEnd - outerStart - occupied) / (roots.length - 1);
    if (!gap.isFinite) return false;
    var cursor = outerStart;
    final replacements = <(DocumentNode, DocumentNode)>[];
    for (final node in roots) {
      final bounds = node.worldBounds;
      final start = horizontally ? bounds.left : bounds.top;
      final delta = cursor - start;
      replacements.add((
        node,
        node.movedTo(
          node.position + (horizontally ? Vec2(delta, 0) : Vec2(0, delta)),
        ),
      ));
      cursor += (horizontally ? bounds.width : bounds.height) + gap;
    }
    return _replaceRoots(
      replacements,
      horizontally ? 'Distribuir horizontalmente' : 'Distribuir verticalmente',
    );
  }

  NodeBounds _selectionBounds(List<DocumentNode> roots) {
    final bounds = roots.map((node) => node.worldBounds);
    final left = bounds.map((item) => item.left).reduce(math.min);
    final top = bounds.map((item) => item.top).reduce(math.min);
    final right = bounds.map((item) => item.right).reduce(math.max);
    final bottom = bounds.map((item) => item.bottom).reduce(math.max);
    return NodeBounds(left, top, right - left, bottom - top);
  }

  NodeBounds _artboardBounds() {
    final size = _document.activeArtboard.size;
    return NodeBounds(0, 0, size.width, size.height);
  }

  bool _replaceRoots(
    List<(DocumentNode, DocumentNode)> replacements,
    String label,
  ) {
    if (replacements.every((pair) => pair.$1 == pair.$2)) return false;
    _document = _history.execute(
      _document,
      ReplaceNodesCommand(label: label, replacements: replacements),
    );
    notifyListeners();
    return true;
  }

  bool renameSelected(String name) {
    final node = selectedNode;
    final normalized = name.trim();
    if (node == null ||
        normalized.isEmpty ||
        normalized == node.name ||
        isDragging ||
        !canEditSelectedNode) {
      return false;
    }
    final replacement = switch (node) {
      RectangleNode() => node.copyWith(name: normalized),
      ShapeNode() => node.copyWith(name: normalized),
      TextNode() => node.copyWith(name: normalized),
      ImageNode() => node.copyWith(name: normalized),
      GroupNode() => node.copyWith(name: normalized),
    };
    return _replaceSelectedNode(replacement, label: 'Cambiar nombre');
  }

  bool updateSelectedSize({double? width, double? height}) {
    final node = selectedNode;
    final nextWidth = width ?? node?.size.width;
    final nextHeight = height ?? node?.size.height;
    if (node == null ||
        nextWidth == null ||
        nextHeight == null ||
        !nextWidth.isFinite ||
        !nextHeight.isFinite ||
        nextWidth <= 0 ||
        nextHeight <= 0) {
      return false;
    }
    final size = Size2(nextWidth, nextHeight);
    final replacement = switch (node) {
      ImageNode() => node.copyWith(size: size),
      ShapeNode() => node.copyWith(size: size),
      RectangleNode() => node.copyWith(
        size: size,
        cornerRadii: node.cornerRadii.clampedTo(size),
      ),
      TextNode() => node.copyWith(size: size),
      GroupNode() => throw StateError('Groups derive their size from children'),
    };
    return _replaceSelectedNode(
      replacement,
      label: 'Cambiar tamaño',
      previewGeometry: true,
    );
  }

  bool updateSelectedColor(ArgbColor color) {
    final node = selectedNode;
    if (node == null || node is GroupNode || node is ImageNode) {
      return false;
    }
    final replacement = switch (node) {
      ShapeNode() => node.copyWith(
        fill: color,
        clearGradient: true,
        clearTexture: true,
      ),
      RectangleNode() => node.copyWith(
        fill: color,
        clearGradient: true,
        clearTexture: true,
      ),
      TextNode() => node.copyWith(
        color: color,
        clearGradient: true,
        clearTexture: true,
      ),
      GroupNode() ||
      ImageNode() => throw StateError('Node does not have a color'),
    };
    return _replaceSelectedNode(replacement, label: 'Cambiar color');
  }

  bool updateSelectedOpacity(double opacity) {
    if (!opacity.isFinite || opacity < 0 || opacity > 1) return false;
    final node = selectedNode;
    if (node is ImageNode) {
      return _replaceSelectedNode(
        node.copyWith(opacity: opacity),
        label: 'Cambiar opacidad',
      );
    }
    final color = switch (node) {
      ShapeNode() => node.fill,
      RectangleNode() => node.fill,
      TextNode() => node.color,
      _ => null,
    };
    if (color == null) return false;
    final alpha = (opacity * 255).round();
    final fill = ArgbColor((alpha << 24) | (color.value & 0x00ffffff));
    final replacement = switch (node) {
      RectangleNode() => node.copyWith(fill: fill),
      ShapeNode() => node.copyWith(fill: fill),
      TextNode() => node.copyWith(color: fill),
      _ => null,
    };
    return replacement != null &&
        _replaceSelectedNode(replacement, label: 'Cambiar opacidad');
  }

  bool beginGlassEdit() {
    final node = selectedNode;
    if (node is TextNode && node.format != null) return false;
    return _beginPropertyEdit(_PropertyEdit.glass);
  }

  void previewGlass(GlassMaterial? material) {
    if (!isEditingGlass) return;
    final before = _propertyStartNode;
    final original = _propertyStartDocument;
    if (before == null || original == null) return;
    final after = withGlass(before, material);
    if (_document.nodeById(before.id) == after) return;
    _document = original.replaceNode(after, incrementRevision: false);
    notifyListeners();
  }

  void endGlassEdit() => _endPropertyEdit(_PropertyEdit.glass);

  bool updateSelectedGlass(GlassMaterial? material) {
    final node = selectedNode;
    if (node == null || node is GroupNode) return false;
    if (material != null && node is TextNode && node.format != null) return false;
    return _replaceSelectedNode(
      withGlass(node, material),
      label: material == null ? 'Quitar cristal' : 'Cambiar cristal',
    );
  }

  bool beginBorderEdit() => _beginPropertyEdit(_PropertyEdit.border);

  void previewBorder(NodeBorder? border) =>
      previewBorders(border == null ? const [] : [border]);

  void previewBorders(List<NodeBorder> borders) {
    if (!isEditingBorder) return;
    final before = _propertyStartNode;
    final original = _propertyStartDocument;
    if (before == null ||
        original == null ||
        borders.length > BorderStack.maximumBorders ||
        borders.any(
          (b) => !supportsTextBorder(before, b) ||
              (!b.widths.isUniform && !supportsBorderSides(before, b)),
        )) {
      return;
    }
    final after = withBorders(before, borders);
    if (_document.nodeById(before.id) == after) return;
    _document = original.replaceNode(after, incrementRevision: false);
    notifyListeners();
  }

  bool updateSelectedBorder(NodeBorder? border) =>
      updateSelectedBorders(border == null ? const [] : [border]);

  bool updateSelectedBorders(List<NodeBorder> borders) {
    final node = selectedNode;
    if (node == null ||
        node is GroupNode ||
        borders.length > BorderStack.maximumBorders ||
        borders.any(
          (b) => !supportsTextBorder(node, b) ||
              (!b.widths.isUniform && !supportsBorderSides(node, b)),
        )) {
      return false;
    }
    return _replaceSelectedNode(
      withBorders(node, borders),
      label: borders.length < bordersOf(node).length
          ? 'Eliminar borde'
          : 'Cambiar borde',
    );
  }

  void endBorderEdit() => _endPropertyEdit(_PropertyEdit.border);

  bool beginColorEdit() => _beginPropertyEdit(_PropertyEdit.color);

  bool beginOpacityEdit() => _beginPropertyEdit(_PropertyEdit.opacity);

  bool beginGeometryEdit() =>
      !isDragging && _beginPropertyEdit(_PropertyEdit.geometry);

  void endGeometryEdit() => _endPropertyEdit(_PropertyEdit.geometry);

  bool _beginPropertyEdit(_PropertyEdit property) {
    cancelDrag(notify: false);
    final node = selectedNode;
    if (node == null || node is GroupNode || !canEditSelectedNode) return false;
    _propertyStartDocument = _document;
    _propertyStartNode = node;
    _propertyEdit = property;
    return true;
  }

  /// Updates the live document without adding revisions or history entries.
  /// Saving/exporting remains blocked until the picker applies or cancels.
  void previewColor(ArgbColor color) {
    if (!isEditingColor) return;
    _previewPropertyColor(color);
  }

  void previewFill(
    ArgbColor color,
    FillGradient? gradient, {
    ImageTexture? texture,
    List<ImageTextureLayer>? textureLayers,
    bool includeBaseColor = false,
  }) {
    if (!isEditingColor) return;
    final before = _propertyStartNode;
    final original = _propertyStartDocument;
    if (before == null || original == null) return;
    final after = switch (before) {
      RectangleNode() => before.copyWith(
        fill: color,
        gradient: gradient,
        clearGradient: gradient == null,
        texture: texture,
        clearTexture: texture == null,
        textureLayers:
            textureLayers ??
            (texture == null
                ? const []
                : [ImageTextureLayer(texture: texture)]),
        includeBaseColor: includeBaseColor,
      ),
      ShapeNode() => before.copyWith(
        fill: color,
        gradient: gradient,
        clearGradient: gradient == null,
        texture: texture,
        clearTexture: texture == null,
        textureLayers:
            textureLayers ??
            (texture == null
                ? const []
                : [ImageTextureLayer(texture: texture)]),
        includeBaseColor: includeBaseColor,
      ),
      TextNode() => before.copyWith(
        color: color,
        gradient: gradient,
        clearGradient: gradient == null,
        texture: texture,
        clearTexture: texture == null,
        textureLayers:
            textureLayers ??
            (texture == null
                ? const []
                : [ImageTextureLayer(texture: texture)]),
        includeBaseColor: includeBaseColor,
      ),
      GroupNode() || ImageNode() => before,
    };
    if (_document.nodeById(before.id) == after) return;
    _document = original.replaceNode(after, incrementRevision: false);
    notifyListeners();
  }

  void previewGradient(FillGradient? gradient) {
    if (!isEditingColor) return;
    final before = _propertyStartNode;
    final original = _propertyStartDocument;
    if (before == null || original == null) return;
    final baseColor = switch (before) {
      RectangleNode() => before.fill,
      ShapeNode() => before.fill,
      TextNode() => before.color,
      _ => const ArgbColor(0xffffffff),
    };
    final base = gradient != null && gradientOf(before) == null
        ? switch (before) {
            RectangleNode() => before.copyWith(
              fill: ArgbColor(0xff000000 | (baseColor.value & 0xffffff)),
            ),
            ShapeNode() => before.copyWith(
              fill: ArgbColor(0xff000000 | (baseColor.value & 0xffffff)),
            ),
            TextNode() => before.copyWith(
              color: ArgbColor(0xff000000 | (baseColor.value & 0xffffff)),
            ),
            _ => before,
          }
        : before;
    final after = withGradient(base, gradient);
    if (_document.nodeById(before.id) == after) return;
    _document = original.replaceNode(after, incrementRevision: false);
    notifyListeners();
  }

  void previewOpacity(double opacity) {
    if (_propertyEdit != _PropertyEdit.opacity ||
        !opacity.isFinite ||
        opacity < 0 ||
        opacity > 1) {
      return;
    }
    final before = _propertyStartNode;
    if (before == null) return;
    if (before is ImageNode) {
      final original = _propertyStartDocument!;
      final after = before.copyWith(opacity: opacity);
      if (_document.nodeById(before.id) == after) return;
      _document = original.replaceNode(after, incrementRevision: false);
      notifyListeners();
      return;
    }
    final color = switch (before) {
      RectangleNode() => before.fill,
      ShapeNode() => before.fill,
      TextNode() => before.color,
      GroupNode() || ImageNode() => null,
    };
    if (color == null) return;
    final fill = ArgbColor(
      ((opacity * 255).round() << 24) | (color.value & 0x00ffffff),
    );
    _previewPropertyColor(fill);
  }

  void _previewPropertyColor(ArgbColor fill) {
    final before = _propertyStartNode;
    final original = _propertyStartDocument;
    if (before == null || original == null) return;
    final after = switch (before) {
      RectangleNode() => before.copyWith(
        fill: fill,
        clearGradient: isEditingColor,
        clearTexture: isEditingColor,
      ),
      ShapeNode() => before.copyWith(
        fill: fill,
        clearGradient: isEditingColor,
        clearTexture: isEditingColor,
      ),
      TextNode() => before.copyWith(
        color: fill,
        clearGradient: isEditingColor,
        clearTexture: isEditingColor,
      ),
      GroupNode() || ImageNode() => before,
    };
    if (_document.nodeById(before.id) == after) return;
    _document = original.replaceNode(after, incrementRevision: false);
    notifyListeners();
  }

  void endColorEdit() => _endPropertyEdit(_PropertyEdit.color);

  void endOpacityEdit() => _endPropertyEdit(_PropertyEdit.opacity);

  bool beginCornerRadiusEdit() =>
      _beginPropertyEdit(_PropertyEdit.cornerRadius);

  void previewCornerRadii(CornerRadii radii) {
    if (!isEditingCornerRadius) return;
    final before = _propertyStartNode;
    final original = _propertyStartDocument;
    if (before is! RectangleNode || original == null) return;
    final after = before.copyWith(cornerRadii: radii.clampedTo(before.size));
    if (_document.nodeById(before.id) == after) return;
    _document = original.replaceNode(after, incrementRevision: false);
    notifyListeners();
  }

  void endCornerRadiusEdit() => _endPropertyEdit(_PropertyEdit.cornerRadius);

  void _endPropertyEdit(_PropertyEdit property) {
    if (_propertyEdit != property) return;
    final original = _propertyStartDocument;
    final before = _propertyStartNode;
    if (original == null || before == null) return;
    final after = _document.nodeById(before.id);
    _clearDragState();
    _document = original;
    if (after != null && after != before) {
      _document = _history.execute(
        original,
        ReplaceNodeCommand(
          before: before,
          after: after,
          label: switch (property) {
            _PropertyEdit.glass =>
              after.glass == null ? 'Quitar cristal' : 'Cambiar cristal',
            _PropertyEdit.color => 'Cambiar color',
            _PropertyEdit.opacity => 'Cambiar opacidad',
            _PropertyEdit.border =>
              bordersOf(after).length < bordersOf(before).length
                  ? 'Eliminar borde'
                  : 'Cambiar borde',
            _PropertyEdit.cornerRadius => 'Cambiar radio',
            _PropertyEdit.geometry => 'Transformar objeto',
          },
        ),
      );
    }
    notifyListeners();
  }

  bool updateSelectedText(String text) {
    final node = selectedNode;
    if (node is! TextNode) {
      return false;
    }
    return _replaceSelectedNode(
      _withText(node, text),
      label: 'Editar texto',
    );
  }

  TextNode _withText(TextNode node, String text) => node.copyWith(
    text: text,
    format: node.format == null && node.canFormatText && text.contains('\n')
        ? const TextBlockFormat()
        : null,
  );

  Iterable<TextNode> _searchableTextNodes({required bool wholeArtboard}) sync* {
    if (!wholeArtboard) {
      if (selectedNode case final TextNode node when canEditSelectedNode) {
        yield node;
      }
      return;
    }
    Iterable<TextNode> visit(List<DocumentNode> nodes) sync* {
      for (final node in nodes) {
        if (!node.visible || node.locked) continue;
        if (node is TextNode) yield node;
        if (node is GroupNode) yield* visit(node.children);
      }
    }
    yield* visit(_document.activeArtboard.nodes);
  }

  int countTextMatches(String query, {required bool wholeArtboard}) {
    if (query.isEmpty) return 0;
    return _searchableTextNodes(wholeArtboard: wholeArtboard).fold(
      0,
      (count, node) => count + query.allMatches(node.text).length,
    );
  }

  bool replaceTextMatches(
    String query,
    String replacement, {
    required bool wholeArtboard,
  }) {
    if (isDragging || query.isEmpty || query == replacement) return false;
    final replacements = <(DocumentNode, DocumentNode)>[];
    for (final node in _searchableTextNodes(wholeArtboard: wholeArtboard)) {
      final text = node.text.replaceAll(query, replacement);
      if (text != node.text) replacements.add((node, _withText(node, text)));
    }
    if (replacements.isEmpty) return false;
    _document = _history.execute(
      _document,
      ReplaceNodesCommand(label: 'Reemplazar texto', replacements: replacements),
    );
    notifyListeners();
    return true;
  }

  bool updateSelectedFontSize(double fontSize) {
    final node = selectedNode;
    if (node is! TextNode || !fontSize.isFinite || fontSize <= 0) {
      return false;
    }
    return _replaceSelectedNode(
      node.copyWith(fontSize: fontSize),
      label: 'Cambiar tamaño de texto',
    );
  }

  bool updateSelectedTextFormat(TextBlockFormat? format, {double? fontSize}) {
    final node = selectedNode;
    if (node is! TextNode ||
        (fontSize != null && (!fontSize.isFinite || fontSize <= 0)) ||
        (format != null && (!format.isValid || !node.canFormatText))) {
      return false;
    }
    return _replaceSelectedNode(
      node.copyWith(
        fontSize: fontSize,
        format: format,
        clearFormat: format == null,
      ),
      label: 'Cambiar formato de texto',
    );
  }

  bool updateSelectedCornerRadius(double cornerRadius, {NodeCorner? corner}) {
    final node = selectedNode;
    if (node is! RectangleNode ||
        !cornerRadius.isFinite ||
        cornerRadius < 0 ||
        cornerRadius > math.min(node.size.width, node.size.height) / 2) {
      return false;
    }
    return _replaceSelectedNode(
      corner == null
          ? node.copyWith(cornerRadius: cornerRadius)
          : node.copyWith(
              cornerRadii: node.cornerRadii.withCorner(corner, cornerRadius),
            ),
      label: 'Cambiar radio',
    );
  }

  bool updateSelectedRotationDegrees(double degrees) {
    final node = selectedNode;
    if (node == null || node is GroupNode || !degrees.isFinite) {
      return false;
    }
    final radians = degrees.remainder(360) * math.pi / 180;
    final replacement = switch (node) {
      ImageNode() => node.copyWith(rotationRadians: radians),
      ShapeNode() => node.copyWith(rotationRadians: radians),
      RectangleNode() => node.copyWith(rotationRadians: radians),
      TextNode() => node.copyWith(rotationRadians: radians),
      GroupNode() => throw StateError('Groups cannot be rotated yet'),
    };
    return _replaceSelectedNode(
      replacement,
      label: 'Rotar nodo',
      previewGeometry: true,
    );
  }

  void selectAt(Vec2 point) {
    final nextSelection = _document.activeArtboard.hitTest(point)?.id;
    if (nextSelection == _selectedNodeId &&
        _selectedNodeIds.length == (nextSelection == null ? 0 : 1)) {
      return;
    }
    _selectedNodeId = nextSelection;
    _selectedNodeIds
      ..clear()
      ..addAll(nextSelection == null ? const [] : [nextSelection]);
    notifyListeners();
  }

  void beginDrag(Vec2 point, {double zoom = 1}) {
    cancelDrag(notify: false);
    final node = _document.activeArtboard.hitTest(point);
    final nextSelection = node?.id;
    final selectionChanged = nextSelection != _selectedNodeId;
    _selectedNodeId = nextSelection;
    _selectedNodeIds
      ..clear()
      ..addAll(nextSelection == null ? const [] : [nextSelection]);
    if (node != null) {
      _dragStartDocument = _document;
      _dragStartPointer = point;
      _dragStartNodePosition = node.position;
      final artboard = _document.activeArtboard;
      _snapSession = _beginSnapSession(node, artboard, zoom);
    }
    if (selectionChanged || node != null) {
      notifyListeners();
    }
  }

  /// The inspector pad moves the current selection, not the object under its
  /// centre. All preview deltas form one reversible history entry.
  bool beginSelectionMove({double zoom = 1}) {
    cancelDrag(notify: false);
    final node = selectedNode;
    if (node == null || node is GroupNode || !canEditSelectedNode) return false;
    _dragStartDocument = _document;
    _dragStartPointer = const Vec2(0, 0);
    _dragStartNodePosition = node.position;
    _snapSession = _beginSnapSession(node, _document.activeArtboard, zoom);
    notifyListeners();
    return true;
  }

  void updateDrag(Vec2 point, {bool bypassSnapping = false}) {
    final startDocument = _dragStartDocument;
    final startPointer = _dragStartPointer;
    final startPosition = _dragStartNodePosition;
    final nodeId = _selectedNodeId;
    if (startDocument == null ||
        startPointer == null ||
        startPosition == null ||
        nodeId == null) {
      return;
    }
    final node = startDocument.nodeById(nodeId);
    if (node == null) {
      cancelDrag();
      return;
    }
    final proposedPosition = startPosition + (point - startPointer);
    final proposed = node.movedTo(proposedPosition);
    final proposedBounds = _snapRect(proposed.worldBounds);
    final snap = _snapSession?.move(proposedBounds, bypass: bypassSnapping);
    final nextPosition = snap == null
        ? proposedPosition
        : proposedPosition +
              Vec2(
                snap.bounds.left - proposedBounds.left,
                snap.bounds.top - proposedBounds.top,
              );
    _snapGuides = snap?.guides ?? const [];
    _document = startDocument.replaceNode(
      node.movedTo(nextPosition),
      incrementRevision: false,
    );
    notifyListeners();
  }

  void endDrag() {
    final startDocument = _dragStartDocument;
    final startPosition = _dragStartNodePosition;
    final nodeId = _selectedNodeId;
    if (startDocument == null || startPosition == null || nodeId == null) {
      cancelDrag();
      return;
    }
    final targetPosition = _document.nodeById(nodeId)?.position;
    _clearDragState();
    _document = startDocument;
    if (targetPosition != null) {
      _document = _history.execute(
        _document,
        MoveNodeCommand(
          nodeId: nodeId,
          from: startPosition,
          to: targetPosition,
        ),
      );
    }
    notifyListeners();
  }

  /// Starts a handle gesture on the current leaf selection. The document is
  /// previewed without revision changes until [endTransform] commits once.
  void beginTransform(TransformHandle handle, Vec2 point, {double zoom = 1}) {
    if (handle == TransformHandle.move) {
      beginDrag(point, zoom: zoom);
      return;
    }
    cancelDrag(notify: false);
    final node = selectedNode;
    if (node == null ||
        node is GroupNode ||
        !canEditSelectedNode ||
        (handle.isRadius && node is! RectangleNode)) {
      return;
    }
    _transformStartDocument = _document;
    _transformStartNode = node;
    _transformStartPointer = point;
    _transformHandle = handle;
    _transformZoom = zoom;
    _snapSession = _beginSnapSession(node, _document.activeArtboard, zoom);
    notifyListeners();
  }

  void updateTransform(Vec2 point, {bool bypassSnapping = false}) {
    final startDocument = _transformStartDocument;
    final node = _transformStartNode;
    final startPointer = _transformStartPointer;
    final handle = _transformHandle;
    if (startDocument == null ||
        node == null ||
        startPointer == null ||
        handle == null) {
      return;
    }
    final DocumentNode preview;
    if (handle.isResize) {
      preview = _resizePreview(
        node,
        handle,
        point - startPointer,
        bypassSnapping: bypassSnapping,
      );
    } else if (handle == TransformHandle.rotate) {
      preview = _rotationPreview(
        node,
        startPointer,
        point,
        bypassSnapping: bypassSnapping,
      );
    } else if (handle.corner case final corner?) {
      preview = _radiusPreview(
        node as RectangleNode,
        corner,
        point - startPointer,
        bypassSnapping: bypassSnapping,
      );
    } else {
      return;
    }
    _document = startDocument.replaceNode(preview, incrementRevision: false);
    notifyListeners();
  }

  void endTransform() {
    final startDocument = _transformStartDocument;
    final before = _transformStartNode;
    final handle = _transformHandle;
    if (startDocument == null || before == null || handle == null) {
      return;
    }
    final after = _document.nodeById(before.id);
    _clearDragState();
    _document = startDocument;
    if (after != null) {
      _document = _history.execute(
        _document,
        ReplaceNodeCommand(
          before: before,
          after: after,
          label: handle.isResize
              ? 'Cambiar tamaño'
              : handle.isRadius
              ? 'Cambiar radio'
              : 'Rotar nodo',
        ),
      );
    }
    notifyListeners();
  }

  DocumentNode _resizePreview(
    DocumentNode node,
    TransformHandle handle,
    Vec2 worldDelta, {
    required bool bypassSnapping,
  }) {
    final edges = handle.resizeEdges;
    final localDelta = rotateOffset(worldDelta, -node.rotationRadians);
    final minimumWidth = math.min(
      node.size.width,
      math.max(4.0, 12 / _transformZoom),
    );
    final minimumHeight = math.min(
      node.size.height,
      math.max(4.0, 12 / _transformZoom),
    );
    var width = node.size.width;
    var height = node.size.height;
    var shiftX = 0.0;
    var shiftY = 0.0;
    if (edges.left) {
      width = math.max(minimumWidth, width - localDelta.x);
      shiftX = (node.size.width - width) / 2;
    } else if (edges.right) {
      width = math.max(minimumWidth, width + localDelta.x);
      shiftX = (width - node.size.width) / 2;
    }
    if (edges.top) {
      height = math.max(minimumHeight, height - localDelta.y);
      shiftY = (node.size.height - height) / 2;
    } else if (edges.bottom) {
      height = math.max(minimumHeight, height + localDelta.y);
      shiftY = (height - node.size.height) / 2;
    }
    final lockRatio = _aspectRatioLockedNodeIds.contains(node.id);
    if (lockRatio) {
      final ratio = node.size.width / node.size.height;
      final widthChange = (width - node.size.width).abs() / node.size.width;
      final heightChange = (height - node.size.height).abs() / node.size.height;
      if (edges.left || edges.right) {
        height = width / ratio;
        shiftY = edges.top
            ? (node.size.height - height) / 2
            : edges.bottom
            ? (height - node.size.height) / 2
            : 0;
      } else if (edges.top || edges.bottom) {
        width = height * ratio;
        shiftX = edges.left
            ? (node.size.width - width) / 2
            : edges.right
            ? (width - node.size.width) / 2
            : 0;
      }
      if ((edges.left || edges.right) && (edges.top || edges.bottom)) {
        if (heightChange > widthChange) {
          width = height * ratio;
          shiftX = edges.left
              ? (node.size.width - width) / 2
              : (width - node.size.width) / 2;
        } else {
          height = width / ratio;
          shiftY = edges.top
              ? (node.size.height - height) / 2
              : (height - node.size.height) / 2;
        }
      }
      final minimumScale = math.max(
        minimumWidth / width,
        minimumHeight / height,
      );
      if (minimumScale > 1) {
        width *= minimumScale;
        height *= minimumScale;
        shiftX = edges.left
            ? (node.size.width - width) / 2
            : edges.right
            ? (width - node.size.width) / 2
            : 0;
        shiftY = edges.top
            ? (node.size.height - height) / 2
            : edges.bottom
            ? (height - node.size.height) / 2
            : 0;
      }
    }
    final rawCenter =
        node.center + rotateOffset(Vec2(shiftX, shiftY), node.rotationRadians);
    final rawPosition = Vec2(rawCenter.x - width / 2, rawCenter.y - height / 2);
    if (node.rotationRadians.abs() < .000001 && !lockRatio) {
      final result = _snapSession?.resize(
        SnapRect(rawPosition.x, rawPosition.y, width, height),
        edges: edges,
        bypass: bypassSnapping,
      );
      _snapGuides = result?.guides ?? const [];
      final snapped = result?.bounds;
      if (snapped == null ||
          snapped.width < minimumWidth ||
          snapped.height < minimumHeight) {
        return _withGeometry(node, rawPosition, Size2(width, height));
      }
      return _withGeometry(
        node,
        Vec2(snapped.left, snapped.top),
        Size2(snapped.width, snapped.height),
      );
    }

    final raw = _withGeometry(node, rawPosition, Size2(width, height));
    final match = lockRatio
        ? null
        : _snapSession?.matchSize(
            width,
            height,
            sourceBounds: _snapRect(raw.worldBounds),
            changeWidth: edges.left || edges.right,
            changeHeight: edges.top || edges.bottom,
            minWidth: minimumWidth,
            minHeight: minimumHeight,
            bypass: bypassSnapping,
          );
    final nextWidth = match?.width ?? width;
    final nextHeight = match?.height ?? height;
    final correction = Vec2(
      edges.left
          ? (width - nextWidth) / 2
          : edges.right
          ? (nextWidth - width) / 2
          : 0,
      edges.top
          ? (height - nextHeight) / 2
          : edges.bottom
          ? (nextHeight - height) / 2
          : 0,
    );
    final center = rawCenter + rotateOffset(correction, node.rotationRadians);
    final result = _withGeometry(
      node,
      Vec2(center.x - nextWidth / 2, center.y - nextHeight / 2),
      Size2(nextWidth, nextHeight),
    );
    _snapGuides = [
      if (match?.snappedWidth == true)
        _rotatedSizeGuide(result, measureWidth: true, label: match!.widthLabel),
      if (match?.snappedHeight == true)
        _rotatedSizeGuide(
          result,
          measureWidth: false,
          label: match!.heightLabel,
        ),
    ];
    return result;
  }

  DocumentNode _rotationPreview(
    DocumentNode node,
    Vec2 startPointer,
    Vec2 point, {
    required bool bypassSnapping,
  }) {
    final center = node.center;
    final initial = math.atan2(
      startPointer.y - center.y,
      startPointer.x - center.x,
    );
    final current = math.atan2(point.y - center.y, point.x - center.x);
    final raw = node.rotationRadians + current - initial;
    final proposed = math.atan2(math.sin(raw), math.cos(raw));
    final result = _snapSession?.rotate(
      proposed,
      sourceBounds: _snapRect(node.worldBounds),
      leverArmPx: math.max(24, node.size.height * _transformZoom / 2 + 28),
      bypass: bypassSnapping,
    );
    final angle = result?.angleRadians ?? proposed;
    final preview = switch (node) {
      ImageNode() => node.copyWith(rotationRadians: angle),
      ShapeNode() => node.copyWith(rotationRadians: angle),
      RectangleNode() => node.copyWith(rotationRadians: angle),
      TextNode() => node.copyWith(rotationRadians: angle),
      GroupNode() => throw StateError('Groups cannot be rotated yet'),
    };
    final end = preview.localToWorld(
      Vec2(0, -node.size.height / 2 - 28 / _transformZoom),
    );
    _snapGuides = result?.snapped == true
        ? [
            SnapGuide(
              kind: SnapGuideKind.rotation,
              axis: SnapAxis.diagonal,
              from: (center.x, center.y),
              to: (end.x, end.y),
              label: result!.label,
            ),
          ]
        : const [];
    return preview;
  }

  RectangleNode _radiusPreview(
    RectangleNode node,
    NodeCorner corner,
    Vec2 worldDelta, {
    required bool bypassSnapping,
  }) {
    final local = rotateOffset(worldDelta, -node.rotationRadians);
    final inwardX =
        corner == NodeCorner.topLeft || corner == NodeCorner.bottomLeft
        ? local.x
        : -local.x;
    final inwardY =
        corner == NodeCorner.topLeft || corner == NodeCorner.topRight
        ? local.y
        : -local.y;
    final maximum = math.min(node.size.width, node.size.height) / 2;
    final raw = (node.cornerRadii.at(corner) + (inwardX + inwardY) / 2).clamp(
      0.0,
      maximum,
    );
    final result = _snapSession?.cornerRadius(
      raw,
      corner: _snapCorner(corner),
      sourceBounds: _snapRect(node.worldBounds),
      ownRadii: SnapCornerRadii(
        topLeft: node.cornerRadii.topLeft,
        topRight: node.cornerRadii.topRight,
        bottomRight: node.cornerRadii.bottomRight,
        bottomLeft: node.cornerRadii.bottomLeft,
      ),
      allowConcentric: node.rotationRadians.abs() < .000001,
      bypass: bypassSnapping,
    );
    final radius = (result?.radius ?? raw).clamp(0.0, maximum);
    final cornerOffset = Vec2(
      corner == NodeCorner.topLeft || corner == NodeCorner.bottomLeft
          ? -node.size.width / 2
          : node.size.width / 2,
      corner == NodeCorner.topLeft || corner == NodeCorner.topRight
          ? -node.size.height / 2
          : node.size.height / 2,
    );
    final inset = Vec2(
      cornerOffset.x < 0 ? radius : -radius,
      cornerOffset.y < 0 ? radius : -radius,
    );
    final start = node.localToWorld(cornerOffset);
    final end = node.localToWorld(cornerOffset + inset);
    _snapGuides = result?.snapped == true
        ? [
            SnapGuide(
              kind: result!.match == SnapRadiusMatch.concentric
                  ? SnapGuideKind.concentric
                  : SnapGuideKind.radius,
              axis: SnapAxis.diagonal,
              from: (start.x, start.y),
              to: (end.x, end.y),
              label: result.label,
            ),
          ]
        : const [];
    return node.copyWith(
      cornerRadii: node.cornerRadii.withCorner(corner, radius),
    );
  }

  void cancelDrag({bool notify = true}) {
    final startDocument =
        _dragStartDocument ?? _transformStartDocument ?? _propertyStartDocument;
    _clearDragState();
    if (startDocument != null) {
      _document = startDocument;
      if (notify) {
        notifyListeners();
      }
    }
  }

  void undo() {
    cancelDrag(notify: false);
    final next = _history.undo(_document);
    if (!identical(next, _document)) {
      _document = next;
      _normalizeSelection();
      notifyListeners();
    }
  }

  void redo() {
    cancelDrag(notify: false);
    final next = _history.redo(_document);
    if (!identical(next, _document)) {
      _document = next;
      _normalizeSelection();
      notifyListeners();
    }
  }

  bool moveLayerAbove(String nodeId, String targetNodeId) {
    if (nodeId == targetNodeId ||
        isDragging ||
        _isLayerLocked(nodeId) ||
        _isLayerLocked(targetNodeId)) {
      return false;
    }
    final source = _document.locateNode(nodeId);
    final target = _document.locateNode(targetNodeId);
    if (source == null ||
        target == null ||
        source.artboardId != target.artboardId) {
      return false;
    }
    var insertionIndex = target.index + 1;
    if (source.parentNodeId == target.parentNodeId &&
        source.index < insertionIndex) {
      insertionIndex--;
    }
    return _moveLayer(
      nodeId: nodeId,
      source: source,
      targetParentNodeId: target.parentNodeId,
      targetIndex: insertionIndex,
    );
  }

  bool moveLayerIntoGroup(String nodeId, String groupId) {
    if (nodeId == groupId ||
        isDragging ||
        _isLayerLocked(nodeId) ||
        _isLayerLocked(groupId)) {
      return false;
    }
    final source = _document.locateNode(nodeId);
    final group = _document.nodeById(groupId);
    if (source == null || group is! GroupNode) {
      return false;
    }
    var insertionIndex = group.children.length;
    if (source.parentNodeId == groupId) {
      insertionIndex--;
    }
    return _moveLayer(
      nodeId: nodeId,
      source: source,
      targetParentNodeId: groupId,
      targetIndex: insertionIndex,
    );
  }

  bool moveLayerToRoot(String nodeId) {
    if (isDragging || _isLayerLocked(nodeId)) {
      return false;
    }
    final source = _document.locateNode(nodeId);
    if (source == null) {
      return false;
    }
    var insertionIndex = _document.activeArtboard.nodes.length;
    if (source.parentNodeId == null) {
      insertionIndex--;
    }
    return _moveLayer(
      nodeId: nodeId,
      source: source,
      targetParentNodeId: null,
      targetIndex: insertionIndex,
    );
  }

  String encodeDocument() => _codec.encode(_document);

  void restoreDocument(String source) {
    final restored = _codec.decode(source);
    _adoptDocument(restored);
    notifyListeners();
  }

  void verifyRoundTrip() {
    restoreDocument(encodeDocument());
  }

  Future<bool> saveToStore() async {
    final store = _documentStore;
    if (_disposed || store == null || isBusy || isDragging) {
      return false;
    }
    final snapshot = _document;
    _setPersistence(PersistencePhase.saving, 'Guardando…');
    try {
      await store.save(snapshot);
      if (_disposed) return false;
      final hasNewerChanges = _document.revision != snapshot.revision;
      if (!hasNewerChanges) {
        _savedRevision = snapshot.revision;
      }
      if (store is DocumentRecoveryStore) {
        await (store as DocumentRecoveryStore).clearRecovery(
          throughRevision: snapshot.revision,
        );
        if (_disposed) return false;
        _recoverySnapshot = snapshot;
        _recoveryPhase = RecoveryPhase.idle;
        _recoveryMessage = 'Los cambios están guardados en la copia principal';
      }
      _setPersistence(
        PersistencePhase.saved,
        hasNewerChanges
            ? 'Guardada rev ${snapshot.revision}; hay cambios posteriores'
            : 'Guardado local · rev ${snapshot.revision}',
      );
      return true;
    } on Object catch (error) {
      if (_disposed) return false;
      _setPersistence(PersistencePhase.failed, 'Error al guardar: $error');
      return false;
    }
  }

  Future<bool> loadFromStore({
    bool discardUnsavedChanges = false,
    bool recoverAutosave = false,
  }) async {
    final store = _documentStore;
    if (_disposed || store == null || isBusy || isDragging) {
      return false;
    }
    if (hasUnsavedChanges && !discardUnsavedChanges) {
      _setPersistence(
        PersistencePhase.confirmationRequired,
        'Hay cambios sin guardar',
      );
      return false;
    }
    cancelDrag(notify: false);
    final previousDocument = _document;
    _setPersistence(PersistencePhase.loading, 'Abriendo…');
    try {
      final stored = recoverAutosave && store is DocumentRecoveryStore
          ? await (store as DocumentRecoveryStore).loadWithRecovery()
          : await store.load();
      if (_disposed) return false;
      if (!identical(_document, previousDocument) || isDragging) {
        _setPersistence(
          PersistencePhase.confirmationRequired,
          'Hay cambios nuevos. Se conserva la sesión actual.',
        );
        return false;
      }
      if (stored == null) {
        if (!_recoveryReady || recoverAutosave) {
          _recoverySnapshot = _document;
        }
        _recoveryReady = true;
        _setPersistence(
          PersistencePhase.empty,
          'Todavía no hay un documento guardado',
        );
        return false;
      }
      if (!recoverAutosave && store is DocumentRecoveryStore) {
        await (store as DocumentRecoveryStore).clearRecovery(
          throughRevision: previousDocument.revision,
        );
        if (_disposed) return false;
        if (!identical(_document, previousDocument) || isDragging) {
          _setPersistence(
            PersistencePhase.confirmationRequired,
            'Hay cambios nuevos. Se conserva la sesión actual.',
          );
          return false;
        }
      }
      _adoptDocument(stored.document);
      _recoveryReady = true;
      _recoverySnapshot = stored.document;
      _savedRevision = stored.source == StoredDocumentSource.recovery
          ? stored.lastSavedRevision
          : stored.document.revision;
      if (stored.source == StoredDocumentSource.recovery) {
        _recoveryPhase = RecoveryPhase.recovered;
        _recoveryMessage = 'Borrador automático recuperado. Guarda para confirmar los cambios.';
        _setPersistence(PersistencePhase.recovered, _recoveryMessage);
      } else if (stored.wasRecovered) {
        var repaired = true;
        try {
          await store.save(stored.document);
        } on Object {
          repaired = false;
        }
        if (_disposed) return false;
        _setPersistence(
          PersistencePhase.recovered,
          repaired
              ? 'Documento recuperado desde ${_sourceLabel(stored.source)}'
              : 'Documento recuperado; no se pudo reparar el archivo principal',
        );
      } else {
        _setPersistence(
          PersistencePhase.saved,
          'Documento abierto · rev ${stored.document.revision}',
        );
      }
      if (!recoverAutosave) _recoveryPhase = RecoveryPhase.idle;
      return true;
    } on Object catch (error) {
      if (_disposed) return false;
      _setPersistence(PersistencePhase.failed, 'Error al abrir: $error');
      return false;
    }
  }

  Future<bool> writeRecovery({bool allowGesture = false}) async {
    final store = _documentStore;
    if (_disposed ||
        !recoveryAvailable ||
        store is! DocumentRecoveryStore ||
        _writingRecovery ||
        isBusy ||
        (isDragging && !allowGesture)) {
      return false;
    }
    if (!needsRecovery) return true;
    final snapshot = committedDocument;
    _writingRecovery = true;
    _recoveryPhase = RecoveryPhase.saving;
    _recoveryMessage = 'Guardando borrador automático…';
    notifyListeners();
    try {
      await (store as DocumentRecoveryStore).saveRecovery(snapshot);
      if (_disposed) return false;
      _recoverySnapshot = snapshot;
      _recoveryPhase = RecoveryPhase.saved;
      _recoveryMessage = 'Borrador automático guardado. Usa Guardar para confirmar la copia principal.';
      notifyListeners();
      return true;
    } on Object {
      if (_disposed) return false;
      _recoveryPhase = RecoveryPhase.failed;
      _recoveryMessage =
          'No se pudo proteger el borrador. Reintenta o guarda el proyecto.';
      notifyListeners();
      return false;
    } finally {
      _writingRecovery = false;
    }
  }

  Future<bool> discardRecovery() async {
    final store = _documentStore;
    if (_disposed || _writingRecovery || store is! DocumentRecoveryStore) {
      return false;
    }
    try {
      await (store as DocumentRecoveryStore).clearRecovery();
      if (_disposed) return false;
      _recoverySnapshot = null;
      _recoveryPhase = RecoveryPhase.idle;
      notifyListeners();
      return true;
    } on Object {
      if (_disposed) return false;
      _recoveryPhase = RecoveryPhase.failed;
      _recoveryMessage =
          'No se pudo descartar el borrador. El proyecto sigue abierto.';
      notifyListeners();
      return false;
    }
  }

  Future<DocumentExportResult?> exportDocument(
    DocumentExportFormat format,
  ) async {
    final service = _exportService;
    if (_disposed || service == null || isBusy || isDragging) {
      return null;
    }
    final snapshot = _document;
    _setExport(ExportPhase.exporting, 'Exportando ${format.label}…');
    try {
      final result = await service.export(snapshot, format);
      if (_disposed) return null;
      _setExport(
        ExportPhase.completed,
        '${format.label} exportado en ${result.locationLabel}',
      );
      return result;
    } on Object catch (error) {
      if (_disposed) return null;
      _setExport(ExportPhase.failed, 'Error al exportar: $error');
      return null;
    }
  }

  void _adoptDocument(VectoryDocument document) {
    _document = document;
    _selectedNodeId = null;
    _selectedNodeIds.clear();
    _clearDragState();
    _history.clear();
  }

  void _addNode(DocumentNode node) {
    cancelDrag(notify: false);
    final artboard = _document.activeArtboard;
    _document = _history.execute(
      _document,
      AddNodeCommand(
        artboardId: artboard.id,
        node: node,
        index: artboard.nodes.length,
      ),
    );
    _selectedNodeId = node.id;
    _selectedNodeIds
      ..clear()
      ..add(node.id);
    notifyListeners();
  }

  bool _replaceSelectedNode(
    DocumentNode replacement, {
    required String label,
    bool previewGeometry = false,
  }) {
    final preview = previewGeometry && isEditingGeometry;
    if ((isDragging && !preview) || !canEditSelectedNode) {
      return false;
    }
    final current = selectedNode;
    if (current == null || current.id != replacement.id) {
      return false;
    }
    if (current == replacement) {
      return true;
    }
    if (preview) {
      _document = _document.replaceNode(replacement, incrementRevision: false);
      notifyListeners();
      return true;
    }
    _document = _history.execute(
      _document,
      ReplaceNodeCommand(before: current, after: replacement, label: label),
    );
    notifyListeners();
    return true;
  }

  bool _moveLayer({
    required String nodeId,
    required NodeLocation source,
    required String? targetParentNodeId,
    required int targetIndex,
  }) {
    try {
      final next = _history.execute(
        _document,
        MoveLayerCommand(
          artboardId: source.artboardId,
          nodeId: nodeId,
          fromParentNodeId: source.parentNodeId,
          fromIndex: source.index,
          toParentNodeId: targetParentNodeId,
          toIndex: targetIndex,
        ),
      );
      if (identical(next, _document)) {
        return true;
      }
      _document = next;
      _selectedNodeId = nodeId;
      _selectedNodeIds
        ..clear()
        ..add(nodeId);
      notifyListeners();
      return true;
    } on StateError {
      return false;
    } on RangeError {
      return false;
    }
  }

  Vec2 _nextCreationPosition() {
    final offset = (_document.activeArtboard.nodes.length % 8) * 18.0;
    return Vec2(72 + offset, 72 + offset);
  }

  String _createUniqueNodeId(String prefix, {Set<String> reserved = const {}}) {
    final generator = nodeIdGenerator;
    if (generator != null) {
      final id = generator();
      if (id.isEmpty) {
        throw StateError('Generated node id must not be empty');
      }
      if (_document.nodeById(id) != null || reserved.contains(id)) {
        throw StateError('Generated duplicate node id: $id');
      }
      return id;
    }
    while (true) {
      final id = '$prefix-${_nextNodeSequence++}';
      if (_document.nodeById(id) == null && !reserved.contains(id)) {
        return id;
      }
    }
  }

  void _normalizeSelection() {
    _selectedNodeIds.removeWhere(
      (nodeId) => _document.nodeById(nodeId) == null,
    );
    if (_selectedNodeId != null &&
        !_selectedNodeIds.contains(_selectedNodeId)) {
      _selectedNodeId = _selectedNodeIds.isEmpty ? null : _selectedNodeIds.last;
    }
  }

  void _setPersistence(PersistencePhase phase, String message) {
    _persistencePhase = phase;
    _persistenceMessage = message;
    notifyListeners();
  }

  void _setExport(ExportPhase phase, String message) {
    _exportPhase = phase;
    _exportMessage = message;
    notifyListeners();
  }

  String _sourceLabel(StoredDocumentSource source) {
    return switch (source) {
      StoredDocumentSource.primary => 'archivo principal',
      StoredDocumentSource.temporary => 'escritura temporal',
      StoredDocumentSource.backup => 'copia de respaldo',
      StoredDocumentSource.recovery => 'borrador automático',
    };
  }

  void _clearDragState() {
    _snapSession?.clear();
    _snapSession = null;
    _snapGuides = const [];
    _dragStartDocument = null;
    _dragStartPointer = null;
    _dragStartNodePosition = null;
    _transformStartDocument = null;
    _transformStartNode = null;
    _transformStartPointer = null;
    _transformHandle = null;
    _propertyStartDocument = null;
    _propertyStartNode = null;
    _propertyEdit = null;
    _transformZoom = 1;
  }

  SnapSession _beginSnapSession(
    DocumentNode node,
    Artboard artboard,
    double zoom,
  ) {
    return const SnapEngine().begin(
      canvas: SnapRect(0, 0, artboard.size.width, artboard.size.height),
      targets: _snapTargets(artboard.nodes),
      selectedIds: {node.id},
      zoom: zoom,
    );
  }
}

SnapRect _snapRect(NodeBounds bounds) =>
    SnapRect(bounds.left, bounds.top, bounds.width, bounds.height);

DocumentNode _withGeometry(DocumentNode node, Vec2 position, Size2 size) =>
    switch (node) {
      ShapeNode() => node.copyWith(position: position, size: size),
      ImageNode() => node.copyWith(position: position, size: size),
      RectangleNode() => node.copyWith(
        position: position,
        size: size,
        cornerRadii: node.cornerRadii.clampedTo(size),
      ),
      TextNode() => node.copyWith(position: position, size: size),
      GroupNode() => throw StateError('Groups derive their geometry'),
    };

SnapCorner _snapCorner(NodeCorner corner) => switch (corner) {
  NodeCorner.topLeft => SnapCorner.topLeft,
  NodeCorner.topRight => SnapCorner.topRight,
  NodeCorner.bottomRight => SnapCorner.bottomRight,
  NodeCorner.bottomLeft => SnapCorner.bottomLeft,
};

SnapGuide _rotatedSizeGuide(
  DocumentNode node, {
  required bool measureWidth,
  required String label,
}) {
  final width = node.size.width;
  final height = node.size.height;
  final start = node.localToWorld(
    measureWidth
        ? Vec2(-width / 2, height / 2 + 16)
        : Vec2(width / 2 + 16, -height / 2),
  );
  final end = node.localToWorld(
    measureWidth
        ? Vec2(width / 2, height / 2 + 16)
        : Vec2(width / 2 + 16, height / 2),
  );
  return SnapGuide(
    kind: SnapGuideKind.size,
    axis: SnapAxis.diagonal,
    from: (start.x, start.y),
    to: (end.x, end.y),
    label: label,
  );
}

Iterable<SnapTarget> _snapTargets(
  List<DocumentNode> nodes, {
  bool parentLocked = false,
}) sync* {
  for (final node in nodes) {
    if (!node.visible) continue;
    final locked = parentLocked || node.locked;
    if (node case GroupNode(:final children)) {
      yield* _snapTargets(children, parentLocked: locked);
      continue;
    }
    yield SnapTarget(
      id: node.id,
      locked: locked,
      bounds: _snapRect(node.worldBounds),
      angleRadians: node.rotationRadians,
      localSize: SnapSize(node.size.width, node.size.height),
      cornerRadii: node is RectangleNode
          ? SnapCornerRadii(
              topLeft: node.cornerRadii.topLeft,
              topRight: node.cornerRadii.topRight,
              bottomRight: node.cornerRadii.bottomRight,
              bottomLeft: node.cornerRadii.bottomLeft,
            )
          : null,
    );
  }
}

int _countNodes<T extends DocumentNode>(List<DocumentNode> nodes) {
  var count = 0;
  for (final node in nodes) {
    if (node is T) {
      count++;
    }
    if (node case GroupNode(:final children)) {
      count += _countNodes<T>(children);
    }
  }
  return count;
}
