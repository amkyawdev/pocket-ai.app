import 'package:flutter/material.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';

class DocsScreen extends StatelessWidget {
  const DocsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        for (final section in _sections) ...[
          _DocSection(
            icon: section.icon,
            title: section.title,
            blocks: section.blocks,
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _DocSection2 {
  const _DocSection2({
    required this.icon,
    required this.title,
    required this.blocks,
  });
  final IconData icon;
  final String title;
  final List<String> blocks;
}

const _sections = [
  _DocSection2(
    icon: Icons.rocket_launch_outlined,
    title: 'Setup & build',
    blocks: [
      'h|Prerequisites: Flutter (3.50+), Dart 3.14+, Android SDK 36 with a '
          'device/emulator, or Xcode for iOS.',
      'c|flutter pub get\nflutter run           # launch on a device\n'
          'flutter test          # run all tests\n'
          'flutter analyze       # static analysis\n'
          'flutter build apk     # Android build',
    ],
  ),
  _DocSection2(
    icon: Icons.key_outlined,
    title: 'Recap model providers',
    blocks: [
      'b|Add your own keys in API Keys & Recap Model. They are stored in the '
          'secure vault and are never logged or committed.',
      'b|Providers are not all OpenAI-compatible: Gemini uses GenerateContent, '
          'Claude uses the Messages API, MiniMax uses chatcompletion_v2 (Group '
          'ID header), OpenAI/Groq use /chat/completions. Each has a dedicated '
          'adapter and a connection test.',
      'b|Recap generation needs a provider key. Without one, the app offers a '
          'clearly-labelled demo generator — it never fakes a remote success.',
    ],
  ),
  _DocSection2(
    icon: Icons.folder_copy_outlined,
    title: 'Permissions & storage layout',
    blocks: [
      'h|On-device locations:',
      'c|media/          uploaded images & movies\n'
          'documents/      imported SRT / TXT\n'
          'subtitles/      parsed/edited subtitle files\n'
          'scripts/        generated recap scripts\n'
          'projects/       project files\n'
          'output/         exports (→ Movies/pocketrecap when a real encoder is wired)',
      'b|No special permissions are requested: everything lives in app storage '
          'on iOS and Android. Public Movies/pocketrecap needs a MediaStore '
          'bridge (documented external setup).',
    ],
  ),
  _DocSection2(
    icon: Icons.movie_filter_outlined,
    title: 'Supported formats & render',
    blocks: [
      'h|Recap sources:',
      'b|Video: mp4, mov, mkv, webm, avi, m4v, 3gp — or images (jpg, png, '
          'webp). SRT/TXT subtitles. Transcript paste.',
      'h|Render presets:',
      'b|Aspect 9:16, 16:9, 1:1, 4:5; quality 720p/1080p/4K; fps 24/30/60. The '
          'FFmpeg command builder targets standard maintained builds '
          '(libx264, aac, ass subtitle burn-in, setpts/atempo).',
    ],
  ),
  _DocSection2(
    icon: Icons.science_outlined,
    title: 'Honest limitations',
    blocks: [
      'b|• URL retrieval (downloading a remote video/audio) is not bundled — it '
          'needs a backend + transcription service and must respect each '
          'platform\'s terms. Upload or paste instead.',
      'b|• Render uses a demo pipeline that writes a manifest, not a real video '
          '— a real FFmpeg binary is isolated behind RenderService.',
      'b|• Editor preview is simulated; real frame playback needs a video '
          'renderer.',
      'b|• Auth is on-device demo until a backend (e.g. Supabase/Firebase) is '
          'wired through AuthRepository.',
    ],
  ),
];

class _DocSection extends StatelessWidget {
  const _DocSection({
    required this.icon,
    required this.title,
    required this.blocks,
  });
  final IconData icon;
  final String title;
  final List<String> blocks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: theme.colorScheme.surfaceContainerHighest,
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: ExpansionTile(
        leading: Icon(icon, color: AppColors.electricBlue),
        title: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        iconColor: AppColors.electricBlue,
        collapsedIconColor: AppColors.electricBlue,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [for (final block in blocks) _BlockView(text: block)],
      ),
    );
  }
}

class _BlockView extends StatelessWidget {
  const _BlockView({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = text.startsWith('h|');
    final code = text.startsWith('c|');
    final content = header
        ? text.substring(2)
        : code
        ? text.substring(2)
        : text.substring(text.startsWith('b|') ? 2 : 0);

    if (header) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 6),
        child: Text(
          content,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }
    if (code) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: const Color(0xFF0A0A12),
        ),
        child: Text(
          content,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            color: Colors.white70,
            height: 1.5,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        content,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
          height: 1.5,
        ),
      ),
    );
  }
}
