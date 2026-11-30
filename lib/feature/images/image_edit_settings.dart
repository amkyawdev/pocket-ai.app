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
    this.cropAspect = 'original',
    this.outputLongEdge = 0,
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

  /// original | 1:1 | 16:9 | 9:16 | 4:5
  final String cropAspect;

  /// 0 = keep original longest edge; otherwise target longest edge in px.
  final int outputLongEdge;

  static const filters = ['none', 'mono', 'warm', 'cool', 'vivid'];
  static const cropAspects = ['original', '1:1', '16:9', '9:16', '4:5'];
  static const cropAspectLabels = {
    'original': 'Original',
    '1:1': '1:1',
    '16:9': '16:9',
    '9:16': '9:16',
    '4:5': '4:5',
  };
  static const outputLongEdges = [0, 1080, 720, 480];
  static const outputLongEdgeLabels = {
    0: 'Original',
    1080: '1080p',
    720: '720p',
    480: '480p',
  };

  static double? aspectRatioValue(String aspect) => switch (aspect) {
    '1:1' => 1.0,
    '16:9' => 16 / 9,
    '9:16' => 9 / 16,
    '4:5' => 4 / 5,
    _ => null,
  };

  /// Centre-crop rectangle (in source pixels) for the chosen aspect.
  static ({double left, double top, double width, double height}) centerCropRect(
    int srcW,
    int srcH,
    String aspect,
  ) {
    if (srcW <= 0 || srcH <= 0) {
      return (left: 0, top: 0, width: 1, height: 1);
    }
    final target = aspectRatioValue(aspect);
    if (target == null) {
      return (left: 0, top: 0, width: srcW.toDouble(), height: srcH.toDouble());
    }
    final srcRatio = srcW / srcH;
    double w;
    double h;
    if (srcRatio > target) {
      h = srcH.toDouble();
      w = h * target;
    } else {
      w = srcW.toDouble();
      h = w / target;
    }
    return (left: (srcW - w) / 2, top: (srcH - h) / 2, width: w, height: h);
  }

  /// Output pixel size for the crop + target longest edge (aspect preserved).
  static ({int width, int height}) outputSizeFor(
    int srcW,
    int srcH,
    String aspect,
    int longEdge,
  ) {
    final rect = centerCropRect(srcW, srcH, aspect);
    final ratio = rect.width / rect.height;
    final base = longEdge <= 0
        ? (rect.width > rect.height ? rect.width : rect.height)
        : longEdge.toDouble();
    final w = ratio >= 1 ? base : base * ratio;
    final h = ratio >= 1 ? base / ratio : base;
    return (
      width: w.round().clamp(1, 8192),
      height: h.round().clamp(1, 8192),
    );
  }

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
    String? cropAspect,
    int? outputLongEdge,
  }) => ImageEditSettings(
    brightness: brightness ?? this.brightness,
    contrast: contrast ?? this.contrast,
    saturation: saturation ?? this.saturation,
    rotationQuarterTurns: rotationQuarterTurns ?? this.rotationQuarterTurns,
    filter: filter ?? this.filter,
    cropAspect: cropAspect ?? this.cropAspect,
    outputLongEdge: outputLongEdge ?? this.outputLongEdge,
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
    'cropAspect': cropAspect,
    'outputLongEdge': outputLongEdge,
  };

  factory ImageEditSettings.fromJson(Map<String, dynamic> json) =>
      ImageEditSettings(
        brightness: (json['brightness'] as num?)?.toDouble() ?? 0,
        contrast: (json['contrast'] as num?)?.toDouble() ?? 1,
        saturation: (json['saturation'] as num?)?.toDouble() ?? 1,
        rotationQuarterTurns: (json['rotationQuarterTurns'] as num?)?.toInt() ?? 0,
        filter: json['filter'] as String? ?? 'none',
        cropAspect: json['cropAspect'] as String? ?? 'original',
        outputLongEdge: (json['outputLongEdge'] as num?)?.toInt() ?? 0,
      );
}