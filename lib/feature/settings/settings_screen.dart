import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/feature/audio/tts_repository.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/section_header.dart';
import 'package:pocket_studio/l10n/app_localizations.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        SectionHeader(title: l10n.settingsAppearance),
        _ThemeSection(),
        const SizedBox(height: 18),
        SectionHeader(title: l10n.settingsLanguage),
        _LanguageSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Recap Engine'),
        const _PromptSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Text-to-Speech (ElevenLabs)'),
        const _TtsSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Profile & privacy'),
        const _ProfileSection(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Navigation'),
        const _MoreSection(),
      ],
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
    final locale = ref.watch(localeProvider);
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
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
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.translate_rounded, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.settingsInterfaceLanguage,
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
                    value: locale?.languageCode ?? 'system',
                    items: [
                      DropdownMenuItem(
                        value: 'system',
                        child: Text(l10n.languageSystem),
                      ),
                      DropdownMenuItem(
                        value: 'en',
                        child: Text(l10n.languageEnglish),
                      ),
                      DropdownMenuItem(
                        value: 'my',
                        child: Text(l10n.languageMyanmar),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) ref.read(localeProvider.notifier).set(v);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Sets the default language for recap scripts and subtitles. The '
            'interface language switches Material/localisation locale at runtime '
            '(full app-string translation is incremental).',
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

/// ElevenLabs TTS configuration: API key (secure vault) + 6 Myanmar voice IDs.
class _TtsSection extends ConsumerStatefulWidget {
  const _TtsSection();

  @override
  ConsumerState<_TtsSection> createState() => _TtsSectionState();
}

class _TtsSectionState extends ConsumerState<_TtsSection> {
  final _key = TextEditingController();
  final Map<String, TextEditingController> _voices = {
    for (final n in TtsRepository.voiceNames) n: TextEditingController(),
  };
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final repo = ref.read(ttsRepositoryProvider);
    final key = await repo.key();
    final voices = await repo.voices();
    if (!mounted) return;
    setState(() {
      _key.text = key ?? '';
      voices.forEach((name, id) {
        _voices[name]?.text = id;
      });
      _loaded = true;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(ttsRepositoryProvider);
      await repo.setKey(_key.text);
      for (final entry in _voices.entries) {
        await repo.setVoice(entry.key, entry.value.text);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ElevenLabs settings saved.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save TTS settings.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _key.dispose();
    for (final c in _voices.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_loaded) {
      return const GlowCard(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          height: 40,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
    }
    return GlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _key,
            obscureText: true,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'ElevenLabs API key',
              hintText: 'xi-…',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Voice IDs (paste from ElevenLabs → Voices)',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          for (final name in TtsRepository.voiceNames) ...[
            TextField(
              controller: _voices[name],
              autocorrect: false,
              decoration: InputDecoration(
                labelText: '$name — voice ID',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: Text(_saving ? 'Saving…' : 'Save ElevenLabs settings'),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Key is stored in the secure vault and only sent to ElevenLabs.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
