/// Data handed from the editor to the native Media3 Media Engine screen so the
/// user can export the current clip with the previewed subtitle burned in.
///
/// This is the bridge between the editor's *preview* overlay and Media3's
/// *encoded* burn-in (`BitmapOverlay`), keeping the two clearly separate.
class MediaEngineHandoff {
  const MediaEngineHandoff({
    required this.inputPath,
    this.subtitleText,
    this.subtitlePosition = 0,
    this.subtitleFontSize = 48,
  });

  final String inputPath;
  final String? subtitleText;

  /// 0 = bottom, 1 = center, 2 = top (matches the native export contract).
  final int subtitlePosition;
  final int subtitleFontSize;

  /// Maps a normalised overlay Y (0 top … 1 bottom) to the burn-in position
  /// enum: top third → top (2), bottom third → bottom (0), else center (1).
  static int positionForOffset(double dy) {
    if (dy < 0.33) return 2;
    if (dy > 0.66) return 0;
    return 1;
  }
}