import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// UI preferences live outside project files and the undo history.
final class InspectorPreferences {
  Future<void> _pendingWrite = Future.value();

  Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      final directory = await getApplicationSupportDirectory();
      return File('${directory.path}/inspector-sections.txt');
    } on MissingPluginException {
      return null;
    } on MissingPlatformDirectoryException {
      return null;
    }
  }

  Future<Set<String>?> load() async {
    try {
      final file = await _file();
      if (file == null || !await file.exists()) return null;
      return (await file.readAsLines()).where((id) => id.isNotEmpty).toSet();
    } on FileSystemException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> save(Set<String> closedSections) {
    final value = closedSections.join('\n');
    return _pendingWrite = _pendingWrite.then((_) async {
      try {
        final file = await _file();
        if (file == null) return;
        await file.parent.create(recursive: true);
        final draft = File('${file.path}.tmp');
        await draft.writeAsString(value, flush: true);
        await draft.rename(file.path);
      } on FileSystemException {
        // Keep the in-memory preference if the profile is unavailable.
      } on PlatformException {
        // The system may not provide a writable preferences directory.
      }
    });
  }
}
