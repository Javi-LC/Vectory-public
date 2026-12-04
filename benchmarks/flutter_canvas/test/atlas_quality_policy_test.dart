import 'package:flutter_test/flutter_test.dart';
import 'package:vectory_flutter_benchmark/atlas_quality_policy.dart';

void main() {
  const policy = AtlasQualityPolicy();

  test('selects a quality tier from physical sampling demand', () {
    final windows = policy.select(devicePixelRatio: 1.25, viewScale: 0.64);
    final realme = policy.select(devicePixelRatio: 3, viewScale: 0.64);
    final zoomed = policy.select(devicePixelRatio: 3, viewScale: 1);

    expect(windows.pixelRatio, 1.5);
    expect(realme.pixelRatio, 3);
    expect(zoomed.pixelRatio, 6);
  });

  test('holds the current tier while interaction is active', () {
    final selection = policy.select(
      devicePixelRatio: 3,
      viewScale: 1.4,
      currentPixelRatio: 3,
      interactionActive: true,
    );

    expect(selection.pixelRatio, 3);
    expect(selection.screenPixelsPerLogicalPixel, closeTo(4.2, 0.0001));
  });

  test('uses hysteresis when interaction becomes idle', () {
    final retained = policy.select(
      devicePixelRatio: 3,
      viewScale: 0.4,
      currentPixelRatio: 3,
    );
    final downgraded = policy.select(
      devicePixelRatio: 3,
      viewScale: 0.3,
      currentPixelRatio: 3,
    );
    final upgraded = policy.select(
      devicePixelRatio: 3,
      viewScale: 0.91,
      currentPixelRatio: 3,
    );

    expect(retained.pixelRatio, 3);
    expect(downgraded.pixelRatio, 1.5);
    expect(upgraded.pixelRatio, 6);
  });

  test('reports demand beyond the highest tier', () {
    final selection = policy.select(devicePixelRatio: 3, viewScale: 2.5);

    expect(selection.pixelRatio, 6);
    expect(selection.isResolutionLimited, isTrue);
  });

  test('rejects invalid sampling inputs and current tiers', () {
    expect(
      () => policy.select(devicePixelRatio: 0, viewScale: 1),
      throwsArgumentError,
    );
    expect(
      () => policy.select(
        devicePixelRatio: 3,
        viewScale: 1,
        currentPixelRatio: 2,
      ),
      throwsArgumentError,
    );
  });
}
