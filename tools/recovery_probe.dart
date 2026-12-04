import 'dart:convert';
import 'dart:io';

import '../apps/vectory/lib/src/core/model/vectory_document.dart';
import '../apps/vectory/lib/src/infrastructure/persistence/atomic_file_document_store.dart';

/// Storage-only diagnostic. This JIT process does not measure UI frame timing.
Future<void> main() async {
  final results = <Object>[];
  for (final count in [20, 200, 2000]) {
    final directory = await Directory.systemTemp.createTemp(
      'vectory-recovery-probe-',
    );
    try {
      final store = AtomicFileDocumentStore(directory: directory);
      final nodes = List<DocumentNode>.generate(
        count,
        (index) => RectangleNode(
          id: 'node-$index',
          name: 'Rectangle $index',
          position: Vec2((index % 20) * 40.0, (index ~/ 20) * 25.0),
          size: const Size2(30, 20),
          fill: const ArgbColor(0xff5070e0),
        ),
      );
      VectoryDocument document(int revision) => VectoryDocument(
        id: 'probe',
        revision: revision,
        artboards: [
          Artboard(
            id: 'artboard',
            name: 'Storage probe',
            size: const Size2(1000, 700),
            background: const ArgbColor(0xffffffff),
            nodes: nodes,
          ),
        ],
      );
      await store.save(document(0));
      final manual = await store.primaryFile.readAsBytes();
      await store.saveRecovery(document(1)); // Warm-up excluded from samples.
      final writes = <double>[];
      final reads = <double>[];
      for (var revision = 2; revision <= 6; revision++) {
        final watch = Stopwatch()..start();
        await store.saveRecovery(document(revision));
        writes.add(watch.elapsedMicroseconds / 1000);
        watch.reset();
        final restored = await store.loadWithRecovery();
        reads.add(watch.elapsedMicroseconds / 1000);
        watch.stop();
        if (restored?.document != document(revision)) {
          throw StateError('Recovery differs from the committed snapshot');
        }
      }
      final after = await store.primaryFile.readAsBytes();
      final unchanged =
          manual.length == after.length &&
          List.generate(
            manual.length,
            (i) => manual[i] == after[i],
          ).every((v) => v);
      if (!unchanged) throw StateError('Recovery altered the manual save');
      results.add({
        'nodes': count,
        'journalBytes': await store.recoveryFile.length(),
        'writeMilliseconds': writes,
        'readMilliseconds': reads,
        'manualUnchanged': unchanged,
      });
    } finally {
      await directory.delete(recursive: true);
    }
  }
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'os': Platform.operatingSystemVersion,
      'dart': Platform.version,
      'mode':
          'Dart JIT; one warm-up, five sequential samples per synthetic scene',
      'scope': 'JSON validation/encoding, journal flush/rotation, and recovery read; no UI or GPU',
      'results': results,
    }),
  );
}
