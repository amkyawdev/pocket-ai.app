import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme/colors.dart';
import '../../shared/widgets/app_version_label.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/section_header.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const SectionHeader(title: 'Appearance'),
        _ThemeSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Language'),
        _LanguageSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Recap Engine'),
        const _PromptSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Storage & media'),
        const _StorageSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Profile & privacy'),
        const _ProfileSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'System'),
        const _SystemSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Navigation'),
        const _MoreSection(),
      ],
    );
  }
}

class _SystemSection extends StatelessWidget {
  const _SystemSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppVersionLabel(
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 10),
          _sysRow(theme, Icons.movie_filter_outlined, 'Render engine',
              'FFmpeg (libx264)'),
          _sysRow(theme, Icons.storage_outlined, 'Storage',
              'On-device · app documents'),
          _sysRow(theme, Icons.dns_outlined, 'Auth',
              'On-device demo / Cloudflare'),
          _sysRow(theme, Icons.key_rounded, 'Keys',
              'Secure vault, never logged'),
        ],
      ),
    );
  }

  Widget _sysRow(ThemeData theme, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.violetBright),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeSection extends ConsumerWidget {
  const _ThemeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final controller = ref.read(themeModeProvider.notifier);
    final theme = Theme.of(context);

    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.brightness_6_outlined, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Theme',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined, size: 18),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined, size: 18),
                  label: Text('Dark'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.settings_brightness_outlined, size: 18),
                  label: Text('System'),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (s) => controller.set(s.first),
              showSelectedIcon: false,
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageSection extends ConsumerWidget {
  const _LanguageSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsStoreProvider);
    final theme = Theme.of(context);
    const languages = <String, String>{
      'en': 'English',
      'es': 'Español',
      'fr': 'Français',
      'id': 'Bahasa Indonesia',
      'my': 'မြန်မာ',
      'th': 'ไทย',
    };

    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.language_rounded, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'App language',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: languages.containsKey(settings.appLanguage)
                        ? settings.appLanguage
                        : 'en',
                    items: [
                      for (final entry in languages.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(
                            entry.value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) settings.setAppLanguage(v);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Sets the default language for recap scripts and subtitles. Full '
            'in-app UI localization is planned.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _PromptSection extends ConsumerStatefulWidget {
  const _PromptSection();

  @override
  ConsumerState<_PromptSection> createState() => _PromptSectionState();
}

class _PromptSectionState extends ConsumerState<_PromptSection> {
  final _prompt = TextEditingController();
  final _script = TextEditingController();
  bool _scriptValid = true;
  String? _scriptError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settings = ref.read(settingsStoreProvider);
      _prompt.text = settings.systemPromptCustom;
      _script.text = settings.recapSkillScript;
    });
  }

  @override
  void dispose() {
    _prompt.dispose();
    _script.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsStoreProvider);
    final theme = Theme.of(context);

    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Automatic system prompt'),
            subtitle: const Text(
              'Feeds the prompt below to the recap model when enabled.',
            ),
            value: settings.autoSystemPrompt,
            onChanged: (v) => settings.setAutoSystemPrompt(v),
          ),
          TextField(
            controller: _prompt,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'System prompt'),
          ),
          const SizedBox(height: 12),
          Text(
            'Recap Skill Script (JSON)',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _script,
            minLines: 8,
            maxLines: 12,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: InputDecoration(
              labelText: 'Workflow script',
              errorText: _scriptValid ? null : (_scriptError ?? 'Invalid JSON'),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () {
                  final text = _script.text.trim();
                  try {
                    jsonDecode(text);
                    setState(() {
                      _scriptValid = true;
                      _scriptError = null;
                    });
                    settings.setRecapSkillScript(text);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Skill script is valid JSON.'),
                      ),
                    );
                  } catch (_) {
                    setState(() {
                      _scriptValid = false;
                      _scriptError = 'The skill script must be valid JSON.';
                    });
                  }
                },
                child: const Text('Validate JSON'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  settings.setSystemPromptCustom(_prompt.text);
                  try {
                    jsonDecode(_script.text.trim());
                    settings.setRecapSkillScript(_script.text.trim());
                    setState(() {
                      _scriptValid = true;
                      _scriptError = null;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Settings saved.')),
                    );
                  } catch (_) {
                    setState(() {
                      _scriptValid = false;
                      _scriptError =
                          'JSON is invalid — fix it before saving the script.';
                    });
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
          if (settings.systemPromptCustom.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            const _WorkflowStatusCard(),
          ],
        ],
      ),
    );
  }
}

class _StorageSection extends StatelessWidget {
  const _StorageSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const rows = [
      ('Gallery / media', 'media/', 'Uploaded images & movies'),
      ('Documents', 'documents/', 'Imported SRT & TXT files'),
      ('Subtitles', 'subtitles/', 'Parsed & edited subtitle files'),
      ('Scripts', 'scripts/', 'Generated recap scripts'),
      ('Projects', 'projects/', 'Project files'),
      ('Exports', 'output/ → Movies/pocketrecap', 'Rendered videos'),
    ];
    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'On-device file layout',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final (kind, dir, desc) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      kind,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dir,
                          style: TextStyle(
                            color: AppColors.electricBlueBright,
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                        ),
                        Text(
                          desc,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Videos and images you pick are copied into media/. Exported videos '
            'target Movies/pocketrecap once a real renderer is wired.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSection extends ConsumerWidget {
  const _ProfileSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authStateProvider);
    final user = auth.user;

    Future<void> confirmDelete() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete account?'),
          content: const Text(
            'This removes your account and your local data from this device. '
            'In the demo build no server copy exists.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (ok == true) {
        await ref.read(authStateProvider.notifier).deleteAccount();
        if (context.mounted) context.go('/auth');
      }
    }

    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              backgroundColor: AppColors.violet,
              child: Icon(Icons.person_outline, color: Colors.white),
            ),
            title: Text(
              user?.displayName ?? 'Pocket Studio user',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: Text(user?.email ?? ''),
            trailing: null,
          ),
          const Divider(),
          TextButton.icon(
            onPressed: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) context.go('/auth');
            },
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Log out'),
          ),
          TextButton.icon(
            onPressed: confirmDelete,
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.delete_forever_outlined, size: 18),
            label: const Text('Delete account'),
          ),
        ],
      ),
    );
  }
}

class _MoreSection extends StatelessWidget {
  const _MoreSection();

  @override
  Widget build(BuildContext context) {
    const rows = <(IconData, String, String)>[
      (Icons.key_outlined, 'API Keys & Models', '/app/api-keys'),
      (Icons.subtitles_outlined, 'Subtitle Studio', '/app/movie-subtitles'),
      (Icons.auto_fix_high_rounded, 'Motion Effects', '/app/movie-effects'),
      (Icons.movie_filter_outlined, 'Render & Export', '/app/render'),
      (Icons.menu_book_outlined, 'Documentation', '/app/docs'),
      (Icons.admin_panel_settings_outlined, 'Admin', '/app/admin'),
      (Icons.info_outline_rounded, 'About', '/app/about'),
    ];
    return GlowCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final (icon, label, route) in rows)
            ListTile(
              dense: true,
              leading: Icon(icon, size: 20),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right_rounded, size: 18),
              onTap: () => context.go(route),
            ),
        ],
      ),
    );
  }
}

/// Animated live "workflow" visual shown on Settings when a system prompt is
/// set: a node-graph (Input → Analyze → Script → Voice → Render → Export) with
/// a pulsing token travelling along the edges (webGL-style feel via a
/// CustomPainter + animation ticker, ran on-device with no network).
class _WorkflowStatusCard extends StatefulWidget {
  const _WorkflowStatusCard();

  @override
  State<_WorkflowStatusCard> createState() => _WorkflowStatusCardState();
}

class _WorkflowStatusCardState extends State<_WorkflowStatusCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(14),
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_tree_outlined,
                size: 18,
                color: AppColors.violetBright,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Recap workflow',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Text(
                'LIVE',
                style: TextStyle(
                  color: AppColors.aqua,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'System prompt enabled — the recap pipeline runs in this order.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) => CustomPaint(
                painter: _WorkflowPainter(progress: _ctrl.value),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkflowPainter extends CustomPainter {
  _WorkflowPainter({required this.progress});

  final double progress;

  static const labels = [
    'Input',
    'Analyze',
    'Script',
    'Voice',
    'Render',
    'Export',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const n = 6;
    final y = size.height * 0.42;
    final xs = [for (var i = 0; i < n; i++) size.width * (i / (n - 1))];

    final edge = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < n - 1; i++) {
      canvas.drawLine(Offset(xs[i], y), Offset(xs[i + 1], y), edge);
    }

    final raw = progress * (n - 1);
    final seg = raw.floor().clamp(0, n - 2);
    final t = raw - seg;
    final px = xs[seg] + (xs[seg + 1] - xs[seg]) * t;
    canvas.drawCircle(
      Offset(px, y),
      10,
      Paint()
        ..color = AppColors.violetBright.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(Offset(px, y), 4, Paint()..color = AppColors.violetBright);

    final activeIndex = (raw).round().clamp(0, n - 1);
    for (var i = 0; i < n; i++) {
      final active = i == activeIndex;
      canvas.drawCircle(
        Offset(xs[i], y),
        7,
        Paint()
          ..style = PaintingStyle.fill
          ..color = active ? AppColors.violet : AppColors.darkSurfaceHigh,
      );
      canvas.drawCircle(
        Offset(xs[i], y),
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = active ? AppColors.violetBright : Colors.white24,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            color: Colors.white54,
            fontSize: 8.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(xs[i] - tp.width / 2, y + 12),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WorkflowPainter old) =>
      old.progress != progress;
}
