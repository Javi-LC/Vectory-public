import 'dart:convert';
import 'dart:async';
import 'dart:io';

import '../../core/model/vectory_document.dart';
import '../../core/persistence/document_codec.dart';
import '../../core/persistence/document_store.dart';
import '../../core/workspace/workspace_catalog.dart';

final class AtomicFileDocumentStore
    implements
        DocumentStore,
        DocumentRecoveryStore,
        DocumentStoreFamily,
        DocumentStoreCatalog,
        WorkspaceCatalogStore {
  AtomicFileDocumentStore({
    required this.directory,
    this.baseName = 'current.vectory.json',
    this.maxDocumentBytes = 64 * 1024 * 1024,
    this.codec = const DocumentCodec(),
  }) : assert(maxDocumentBytes > 0);

  final Directory directory;
  final String baseName;
  final int maxDocumentBytes;
  final DocumentCodec codec;
  static final Map<String, Future<void>> _directoryQueues = {};

  /// The catalog and sibling stores share an I/O queue. A startup scan cannot
  /// open a temporary file while a save is flushing or replacing it on Windows.
  Future<T> _serialize<T>(Future<T> Function() operation) async {
    final key = directory.absolute.path;
    final previous = _directoryQueues[key] ?? Future<void>.value();
    final barrier = Completer<void>();
    final tail = barrier.future;
    _directoryQueues[key] = tail;
    await previous;
    try {
      return await operation();
    } finally {
      barrier.complete();
      if (identical(_directoryQueues[key], tail)) _directoryQueues.remove(key);
    }
  }

  @override
  DocumentStore forDocument(String documentId) {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(documentId)) {
      throw ArgumentError.value(
        documentId,
        'documentId',
        'Unsafe storage identifier',
      );
    }
    return AtomicFileDocumentStore(
      directory: directory,
      baseName: '$documentId.vectory.json',
      maxDocumentBytes: maxDocumentBytes,
      codec: codec,
    );
  }

  @override
  Future<List<StoredDocument>> loadProjects() => _serialize(_loadProjects);

  Future<List<StoredDocument>> _loadProjects() async {
    if (!await directory.exists()) return [];
    final ids = <String>{};
    await for (final entry in directory.list()) {
      if (entry is! File) continue;
      final name = entry.uri.pathSegments.last;
      final match = RegExp(
        r'^(project-[0-9]+-[0-9]+)\.vectory\.json(?:\.recovery)?(?:\.tmp|\.bak)?$',
      ).firstMatch(name);
      if (match != null) ids.add(match.group(1)!);
    }
    final projects = <StoredDocument>[];
    for (final id in ids) {
      final stored = await (forDocument(id) as AtomicFileDocumentStore)
          ._loadWithRecovery();
      if (stored != null) projects.add(stored);
    }
    return projects;
  }

  File get primaryFile => File(_path(baseName));
  File get temporaryFile => File(_path('$baseName.tmp'));
  File get backupFile => File(_path('$baseName.bak'));
  File get recoveryFile => File(_path('$baseName.recovery'));
  File get recoveryTemporaryFile => File(_path('$baseName.recovery.tmp'));
  File get recoveryBackupFile => File(_path('$baseName.recovery.bak'));

  List<_Candidate> _candidates({bool recovery = false}) => [
    _Candidate(
      recovery ? recoveryFile : primaryFile,
      StoredDocumentSource.primary,
      3,
    ),
    _Candidate(
      recovery ? recoveryTemporaryFile : temporaryFile,
      StoredDocumentSource.temporary,
      2,
    ),
    _Candidate(
      recovery ? recoveryBackupFile : backupFile,
      StoredDocumentSource.backup,
      1,
    ),
  ];

  @override
  Future<WorkspaceCatalog?> loadWorkspaceCatalog() => _serialize(() async {
    final valid = <WorkspaceCatalog>[];
    var found = false;
    for (final suffix in ['', '.tmp', '.bak']) {
      final file = File(_path('workspace.catalog.json$suffix'));
      if (!await file.exists()) continue;
      found = true;
      try {
        if (await file.length() > 1024 * 1024) {
          throw const FormatException('Workspace catalog exceeds 1 MiB');
        }
        valid.add(WorkspaceCatalog.decode(await file.readAsString()));
      } on Object {
        /* Another valid candidate may recover this catalog. */
      }
    }
    if (valid.isEmpty) {
      if (found) throw const FormatException('No valid workspace catalog copy');
      return null;
    }
    valid.sort((a, b) => b.revision.compareTo(a.revision));
    return valid.first;
  });

  @override
  Future<void> saveWorkspaceCatalog(WorkspaceCatalog catalog) =>
      _serialize(() async {
        final bytes = utf8.encode(catalog.encode());
        if (bytes.length > 1024 * 1024) {
          throw const FormatException('Workspace catalog exceeds 1 MiB');
        }
        await directory.create(recursive: true);
        final temporary = File(_path('workspace.catalog.json.tmp'));
        final primary = File(_path('workspace.catalog.json'));
        final backup = File(_path('workspace.catalog.json.bak'));
        final writer = await temporary.open(mode: FileMode.write);
        try {
          await writer.writeFrom(bytes);
          await writer.flush();
        } finally {
          await writer.close();
        }
        if (await backup.exists()) await backup.delete();
        if (await primary.exists()) await primary.rename(backup.path);
        try {
          await temporary.rename(primary.path);
        } on FileSystemException {
          if (!await primary.exists() && await backup.exists()) {
            await backup.rename(primary.path);
          }
          rethrow;
        }
      });

  @override
  Future<void> save(VectoryDocument document) =>
      _serialize(() => _save(document));

  Future<void> _save(VectoryDocument document, {bool recovery = false}) async {
    await directory.create(recursive: true);
    final encoded = utf8.encode(codec.encode(document));
    if (encoded.length > maxDocumentBytes) {
      throw DocumentStoreException(
        'Document exceeds the $maxDocumentBytes byte limit',
      );
    }
    final temporary = recovery ? recoveryTemporaryFile : temporaryFile;
    final primary = recovery ? recoveryFile : primaryFile;
    final backup = recovery ? recoveryBackupFile : backupFile;

    final writer = await temporary.open(mode: FileMode.write);
    try {
      await writer.writeFrom(encoded);
      await writer.flush();
    } finally {
      await writer.close();
    }

    if (await backup.exists()) {
      await backup.delete();
    }
    if (await primary.exists()) {
      await primary.rename(backup.path);
    }
    try {
      await temporary.rename(primary.path);
    } on FileSystemException {
      if (!await primary.exists() && await backup.exists()) {
        await backup.rename(primary.path);
      }
      rethrow;
    }
  }

  @override
  Future<StoredDocument?> load() => _serialize(_load);

  Future<StoredDocument?> _load() async =>
      _selectCopy(await _readCopies(_candidates()));

  @override
  Future<StoredDocument?> loadWithRecovery() => _serialize(_loadWithRecovery);

  Future<StoredDocument?> _loadWithRecovery() async {
    final manualCopies = await _readCopies(_candidates());
    final recoveryCopies = await _readCopies(_candidates(recovery: true));
    // An unreadable journal must not be hidden by an otherwise valid manual
    // save: it may contain the user's only newer work.
    final recovery = _selectCopy(recoveryCopies, validateConsistency: true);
    final manual = manualCopies.valid.isEmpty && recovery != null
        ? null
        : _selectCopy(manualCopies, validateConsistency: true);
    if (recovery == null) return manual;
    if (manual != null) {
      _requireCompatible(manual.document, recovery.document);
      if (manual.document.revision >= recovery.document.revision) return manual;
    }
    return StoredDocument(
      document: recovery.document,
      source: StoredDocumentSource.recovery,
      lastSavedRevision: manual?.document.revision,
    );
  }

  @override
  Future<void> saveRecovery(VectoryDocument document) => _serialize(() async {
    final existing = _selectCopy(
      await _readCopies(_candidates(recovery: true)),
      validateConsistency: true,
    );
    if (existing != null) {
      _requireCompatible(existing.document, document);
      // A queued older snapshot cannot replace a newer recovery checkpoint.
      // Report failure: the caller must not mark that older snapshot protected.
      if (existing.document.revision > document.revision) {
        throw const DocumentStoreException(
          'Recovery contains a newer revision than the requested snapshot',
        );
      }
      if (existing.document.revision == document.revision) return;
    }
    await _save(document, recovery: true);
  });

  @override
  Future<void> clearRecovery({int? throughRevision}) => _serialize(() async {
    for (final candidate in _candidates(recovery: true)) {
      final file = candidate.file;
      if (!await file.exists()) continue;
      if (throughRevision != null) {
        try {
          if (await file.length() > maxDocumentBytes) continue;
          final document = codec.decode(await file.readAsString());
          if (document.revision > throughRevision) continue;
        } on Object {
          // Never discard unknown work as a side effect of a manual save.
          continue;
        }
      }
      await file.delete();
    }
  });

  Future<_DocumentCopies> _readCopies(List<_Candidate> candidates) async {
    final existing = <_DecodedCandidate>[];
    final failures = <String>[];
    var foundFile = false;

    for (final candidate in candidates) {
      if (!await candidate.file.exists()) {
        continue;
      }
      foundFile = true;
      try {
        final length = await candidate.file.length();
        if (length > maxDocumentBytes) {
          throw DocumentStoreException(
            '${candidate.source.name} exceeds the byte limit',
          );
        }
        final source = await candidate.file.readAsString();
        existing.add(
          _DecodedCandidate(
            document: codec.decode(source),
            source: candidate.source,
            priority: candidate.priority,
          ),
        );
      } on Object catch (error) {
        failures.add('${candidate.source.name}: $error');
      }
    }

    return _DocumentCopies(existing, failures, foundFile);
  }

  StoredDocument? _selectCopy(
    _DocumentCopies copies, {
    bool validateConsistency = false,
  }) {
    if (!copies.foundFile) return null;
    final existing = copies.valid;
    if (existing.isEmpty) {
      throw DocumentStoreException(
        'No valid document copy. ${copies.failures.join(' | ')}',
      );
    }

    if (validateConsistency) {
      for (var left = 0; left < existing.length; left++) {
        for (var right = left + 1; right < existing.length; right++) {
          _requireCompatible(existing[left].document, existing[right].document);
        }
      }
    }

    existing.sort((left, right) {
      final revisionOrder = right.document.revision.compareTo(
        left.document.revision,
      );
      if (revisionOrder != 0) {
        return revisionOrder;
      }
      return right.priority.compareTo(left.priority);
    });
    final selected = existing.first;
    return StoredDocument(document: selected.document, source: selected.source);
  }

  void _requireCompatible(VectoryDocument left, VectoryDocument right) {
    if (left.id != right.id) {
      throw const DocumentStoreException('Document copies have different IDs');
    }
    if (left.revision == right.revision && left != right) {
      throw const DocumentStoreException(
        'Document copies have conflicting content at the same revision',
      );
    }
  }

  String _path(String fileName) {
    return '${directory.path}${Platform.pathSeparator}$fileName';
  }
}

final class _DocumentCopies {
  const _DocumentCopies(this.valid, this.failures, this.foundFile);

  final List<_DecodedCandidate> valid;
  final List<String> failures;
  final bool foundFile;
}

final class _Candidate {
  const _Candidate(this.file, this.source, this.priority);

  final File file;
  final StoredDocumentSource source;
  final int priority;
}

final class _DecodedCandidate {
  const _DecodedCandidate({
    required this.document,
    required this.source,
    required this.priority,
  });

  final VectoryDocument document;
  final StoredDocumentSource source;
  final int priority;
}
