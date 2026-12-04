import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/library/fill_library.dart';

Future<FillLibraryStore> createAppFillLibraryStore() async {
  final directory = await getApplicationSupportDirectory();
  return AtomicFillLibraryStore(
    Directory('${directory.path}${Platform.pathSeparator}libraries'),
  );
}

final class AtomicFillLibraryStore implements FillLibraryStore {
  AtomicFillLibraryStore(this.directory);
  final Directory directory;
  File file([String suffix = '']) => File(
    '${directory.path}${Platform.pathSeparator}fills.library.json$suffix',
  );
  static const maxBytes = 2 * 1024 * 1024;
  @override
  Future<FillLibrary?> load() async {
    final candidates = <FillLibrary>[];
    var found = false;
    for (final suffix in ['', '.tmp', '.bak']) {
      final candidate = file(suffix);
      if (!await candidate.exists()) continue;
      found = true;
      try {
        if (await candidate.length() > maxBytes) {
          throw const FormatException('Library too large');
        }
        candidates.add(FillLibrary.decode(await candidate.readAsString()));
      } on Object {
        /* Preserve invalid copies; another file may recover them. */
      }
    }
    if (candidates.isEmpty) {
      if (found) throw const FormatException('No valid fill library copy');
      return null;
    }
    candidates.sort((a, b) => b.revision.compareTo(a.revision));
    return candidates.first;
  }

  @override
  Future<void> save(FillLibrary library) async {
    final bytes = utf8.encode(library.encode());
    if (bytes.length > maxBytes) {
      throw const FormatException('Library too large');
    }
    await directory.create(recursive: true);
    final writer = await file('.tmp').open(mode: FileMode.write);
    try {
      await writer.writeFrom(bytes);
      await writer.flush();
    } finally {
      await writer.close();
    }
    if (await file('.bak').exists()) await file('.bak').delete();
    if (await file().exists()) await file().rename(file('.bak').path);
    try {
      await file('.tmp').rename(file().path);
    } on FileSystemException {
      if (!await file().exists() && await file('.bak').exists()) {
        await file('.bak').rename(file().path);
      }
      rethrow;
    }
  }
}
