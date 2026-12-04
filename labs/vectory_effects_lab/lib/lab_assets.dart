import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:vectory/vectory_effects_lab.dart';

/// Package assets are the editor originals, never copied into the Lab.
final class LabAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => rootBundle.load(
    (key.startsWith('assets/fonts/') || key.startsWith('assets/icons/'))
        ? 'packages/vectory/$key'
        : key,
  );
}

Future<void> initializeLabAssets({bool loadFonts = true}) async {
  final bytes = await rootBundle.load(
    'packages/vectory/assets/fonts/InterTextBold.ttf',
  );
  initializeTextOutlineFont(
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  if (loadFonts) {
    for (final name in ['Inter', 'Lucide']) {
      final license = await rootBundle.loadString(
        'assets/licenses/LICENSE-$name.txt',
      );
      LicenseRegistry.addLicense(
        () => Stream.value(LicenseEntryWithLineBreaks([name], license)),
      );
    }
    await (FontLoader('Inter')..addFont(
          rootBundle.load('packages/vectory/assets/fonts/InterVariable.ttf'),
        ))
        .load();
    await (FontLoader('VectoryText')..addFont(
          rootBundle.load('packages/vectory/assets/fonts/InterTextBold.ttf'),
        ))
        .load();
  }
}
