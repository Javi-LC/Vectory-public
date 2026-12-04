import '../model/vectory_document.dart';

enum StoredDocumentSource { primary, temporary, backup, recovery }

final class StoredDocument {
  const StoredDocument({
    required this.document,
    required this.source,
    this.lastSavedRevision,
  });

  final VectoryDocument document;
  final StoredDocumentSource source;

  /// Last readable manual save when [source] is recovery. Null means no
  /// readable manual save exists; recovery does not count as a manual save.
  final int? lastSavedRevision;

  bool get wasRecovered => source != StoredDocumentSource.primary;
}

abstract interface class DocumentStore {
  Future<void> save(VectoryDocument document);
  Future<StoredDocument?> load();
}

/// Optional recovery journal, independent from explicit document saves.
abstract interface class DocumentRecoveryStore {
  Future<StoredDocument?> loadWithRecovery();
  Future<void> saveRecovery(VectoryDocument document);

  /// A revision bound retains newer and unreadable copies. Omitting the bound
  /// explicitly discards every recovery copy, including unreadable ones.
  Future<void> clearRecovery({int? throughRevision});
}

/// A platform adapter may allocate an isolated store for another document.
/// Never share the active document's primary file between workspace tabs.
abstract interface class DocumentStoreFamily {
  DocumentStore forDocument(String documentId);
}

abstract interface class DocumentStoreCatalog {
  Future<List<StoredDocument>> loadProjects();
}

final class DocumentStoreException implements Exception {
  const DocumentStoreException(this.message);

  final String message;

  @override
  String toString() => 'DocumentStoreException: $message';
}
