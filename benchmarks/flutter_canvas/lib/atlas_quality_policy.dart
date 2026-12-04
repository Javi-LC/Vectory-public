class AtlasQualitySelection {
  const AtlasQualitySelection({
    required this.pixelRatio,
    required this.screenPixelsPerLogicalPixel,
    required this.isResolutionLimited,
  });

  final double pixelRatio;
  final double screenPixelsPerLogicalPixel;
  final bool isResolutionLimited;
}

class AtlasQualityPolicy {
  const AtlasQualityPolicy({
    this.levels = const <double>[1.5, 3, 6],
    this.upgradeThreshold = 0.9,
    this.downgradeThreshold = 0.7,
  }) : assert(upgradeThreshold > downgradeThreshold),
       assert(upgradeThreshold <= 1),
       assert(downgradeThreshold > 0);

  final List<double> levels;
  final double upgradeThreshold;
  final double downgradeThreshold;

  AtlasQualitySelection select({
    required double devicePixelRatio,
    required double viewScale,
    double? currentPixelRatio,
    bool interactionActive = false,
  }) {
    if (devicePixelRatio <= 0) {
      throw ArgumentError.value(
        devicePixelRatio,
        'devicePixelRatio',
        'must be positive',
      );
    }
    if (viewScale <= 0) {
      throw ArgumentError.value(viewScale, 'viewScale', 'must be positive');
    }
    _validateLevels();

    final screenPixels = devicePixelRatio * viewScale;
    final currentIndex = currentPixelRatio == null
        ? -1
        : _indexOfLevel(currentPixelRatio);
    var selectedIndex = currentIndex;

    if (selectedIndex < 0) {
      selectedIndex = _initialLevelIndex(screenPixels);
    } else if (!interactionActive) {
      while (selectedIndex < levels.length - 1 &&
          screenPixels > levels[selectedIndex] * upgradeThreshold) {
        selectedIndex++;
      }
      while (selectedIndex > 0 &&
          screenPixels < levels[selectedIndex - 1] * downgradeThreshold) {
        selectedIndex--;
      }
    }

    final selected = levels[selectedIndex];
    return AtlasQualitySelection(
      pixelRatio: selected,
      screenPixelsPerLogicalPixel: screenPixels,
      isResolutionLimited: screenPixels > levels.last * upgradeThreshold,
    );
  }

  int _initialLevelIndex(double screenPixels) {
    for (var index = 0; index < levels.length; index++) {
      if (screenPixels <= levels[index] * upgradeThreshold) return index;
    }
    return levels.length - 1;
  }

  int _indexOfLevel(double value) {
    for (var index = 0; index < levels.length; index++) {
      if ((levels[index] - value).abs() < 0.000001) return index;
    }
    throw ArgumentError.value(
      value,
      'currentPixelRatio',
      'must match a configured quality level',
    );
  }

  void _validateLevels() {
    if (levels.isEmpty) {
      throw StateError('Atlas quality levels cannot be empty');
    }
    var previous = 0.0;
    for (final level in levels) {
      if (level <= previous) {
        throw StateError('Atlas quality levels must be positive and ascending');
      }
      previous = level;
    }
  }
}
