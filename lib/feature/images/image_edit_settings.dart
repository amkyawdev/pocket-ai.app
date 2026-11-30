/// Pure image-edit settings and the colour matrix used for the live preview and
/// saved PNG. Kept Flutter-free apart from [ColorFilter] being applied by the
/// widget; the matrix math is unit-tested.
class ImageEditSettings {
  const ImageEditSettings({
    this.brightness = 0,
    this.contrast = 1,
    this.saturation = 1,
    this.rotationQuarterTurns = 0,
    this.filter = 'none',
  });

  /// -1..1 (0 = unchanged).
  final double brightness;

  /// 0.5..2 (1 = unchanged).
  final double contrast;

  /// 0..2 (1 = unchanged).
  final double saturation;

  /// 0..3 clockwise quarter turns.
  final int rotationQuarterTurns;

  /// none | mono | warm | cool | vivid
  final String filter;

  static const filters = ['none', 'mono', 'warm', 'cool', 'vivid'];

  static const filterLabels = {
    'none': 'None',
    'mono': 'Mono',
    'warm': 'Warm',
    'cool': 'Cool',
    'vivid': 'Vivid',
  };

  ImageEditSettings copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    int? rotationQuarterTurns,
    String? filter,
  }) => ImageEditSettings(
    brightness: brightness ?? this.brightness,
    contrast: contrast ?? this.contrast,
    saturation: saturation ?? this.saturation,
    rotationQuarterTurns: rotationQuarterTurns ?? this.rotationQuarterTurns,
    filter: filter ?? this.filter,
  );

  ImageEditSettings rotate() => copyWith(
    rotationQuarterTurns: (rotationQuarterTurns + 1) % 4,
  );

  ImageEditSettings reset() => const ImageEditSettings();

  /// A 4x5 colour matrix for `ColorFilter.matrix`. Translation column is in the
  /// 0..255 range, matching Flutter's contract.
  List<double> colorMatrix() {
    final s = switch (filter) {
      'mono' => 0.0,
      'vivid' => (saturation * 1.4).clamp(0.0, 2.0),
      _ => saturation.clamp(0.0, 2.0),
    };
    final c = switch (filter) {
      'vivid' => (contrast * 1.1).clamp(0.5, 2.0),
      _ => contrast.clamp(0.5, 2.0),
    };
    final b = (brightness.clamp(-1.0, 1.0)) * 255.0;

    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;

    final m = <double>[
      sr + s, sg, sb, 0, 0, //
      sr, sg + s, sb, 0, 0, //
      sr, sg, sb + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];

    final t = 0.5 * (1 - c) * 255.0 + b;
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 5; col++) {
        final i = row * 5 + col;
        m[i] = col == 4 ? m[i] * c + t : m[i] * c;
      }
    }

    // Subtle tint presets.
    switch (filter) {
      case 'warm':
        m[4] += 14; // +R
        m[14] -= 12; // -B
        break;
      case 'cool':
        m[14] += 14; // +B
        m[4] -= 12; // -R
        break;
    }
    return m;
  }

  Map<String, dynamic> toJson() => {
    'brightness': brightness,
    'contrast': contrast,
    'saturation': saturation,
    'rotationQuarterTurns': rotationQuarterTurns,
    'filter': filter,
  };

  factory ImageEditSettings.fromJson(Map<String, dynamic> json) =>
      ImageEditSettings(
        brightness: (json['brightness'] as num?)?.toDouble() ?? 0,
        contrast: (json['contrast'] as num?)?.toDouble() ?? 1,
        saturation: (json['saturation'] as num?)?.toDouble() ?? 1,
        rotationQuarterTurns: (json['rotationQuarterTurns'] as num?)?.toInt() ?? 0,
        filter: json['filter'] as String? ?? 'none',
      );
}