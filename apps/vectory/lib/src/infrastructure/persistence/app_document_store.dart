import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'atomic_file_document_store.dart';

Future<AtomicFileDocumentStore> createAppDocumentStore() async {
  final supportDirectory = await getApplicationSupportDirectory();
  return AtomicFileDocumentStore(
    directory: Directory(
      '${supportDirectory.path}${Platform.pathSeparator}documents',
    ),
  );
}
