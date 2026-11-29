import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/common/utils/validators.dart';

/// Accepted recap source kinds.
enum RecapSourceType { youtube, tiktok, video, image, transcript }

/// Result of validating a recap input.
class RecapSource {
  const RecapSource({
    required this.type,
    this.url,
    this.localPath,
    this.fileName,
    this.transcript,
    this.durationSec,
  });

  final RecapSourceType type;
  final String? url;
  final String? localPath;
  final String? fileName;
  final String? transcript;
  final double? durationSec;

  String get label => switch (type) {
    RecapSourceType.youtube => 'YouTube',
    RecapSourceType.tiktok => 'TikTok',
    RecapSourceType.video => 'Video file',
    RecapSourceType.image => 'Image',
    RecapSourceType.transcript => 'Transcript text',
  };
}

/// Validates recap inputs. Kept separate so tests can exercise every branch.
class RecapSourceValidator {
  RecapSourceValidator._();

  static RecapSource fromUrl(String input, {required bool isTiktok}) {
    final result = Validators.sourceUrl(input, isTiktok: isTiktok);
    if (!result.isValid) throw ValidationException(result.error!);
    return RecapSource(
      type: isTiktok ? RecapSourceType.tiktok : RecapSourceType.youtube,
      url: input.trim(),
    );
  }

  /// Validates a local file: videos and images are accepted; other extensions
  /// are rejected with a clear message.
  static RecapSource fromLocalPath(String path) {
    final lower = path.toLowerCase();
    const videoExts = ['.mp4', '.mov', '.mkv', '.webm', '.avi', '.m4v', '.3gp'];
    const imageExts = ['.jpg', '.jpeg', '.png', '.webp', '.gif'];
    final isVideo = videoExts.any(lower.endsWith);
    final isImage = imageExts.any(lower.endsWith);
    if (!isVideo && !isImage) {
      throw ValidationException(
        'Unsupported file type for that path. Use a video (${videoExts.join(', ')}) '
        'or an image (${imageExts.join(', ')}).',
      );
    }
    final name = path.split(RegExp(r'[/\\]')).last;
    return RecapSource(
      type: isVideo ? RecapSourceType.video : RecapSourceType.image,
      localPath: path,
      fileName: name,
    );
  }

  static RecapSource fromTranscript(String text) {
    final trimmed = text.trim();
    if (trimmed.length < 80) {
      throw ValidationException(
        'The transcript looks too short. Paste at least ~80 characters of the '
        'spoken or on-screen content.',
      );
    }
    return RecapSource(type: RecapSourceType.transcript, transcript: trimmed);
  }

  /// Whether fetching media from [source] is supported in this build.
  /// URL retrieval (downloading a remote video's audio/metadata) is *not*
  /// bundled because it requires a backend + transcription service and must
  /// respect platform ToS/copyright. We tell the user honestly and fall back
  /// to upload/paste.
  static bool isUrlRetrievalAvailable(RecapSource source) => false;
}
