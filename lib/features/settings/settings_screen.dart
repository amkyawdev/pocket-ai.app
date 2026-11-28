import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme/colors.dart';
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
        const SectionHeader(title: 'Tools & info'),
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
      child: Row(
        children: [
          const Icon(Icons.brightness_6_outlined, size: 20),
          const SizedBox(width: 10),
          Text(
            'Theme',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          SegmentedButton<ThemeMode>(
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
              Text(
                'App language',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: languages.containsKey(settings.appLanguage)
                      ? settings.appLanguage
                      : 'en',
                  items: [
                    for (final entry in languages.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) settings.setAppLanguage(v);
                  },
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
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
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
