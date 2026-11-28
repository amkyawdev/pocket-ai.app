import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../shared/widgets/compact_action_button.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/state_views.dart';

/// Subtitle Studio (F) — works on top of the generated recap script and the
/// shared SRT engine used by the Subtitles feature.
class SubtitleStudioScreen extends ConsumerStatefulWidget {
  const SubtitleStudioScreen({super.key});

  @override
  ConsumerState<SubtitleStudioScreen> createState() =>
      _SubtitleStudioScreenState();
}

class _SubtitleStudioScreenState extends ConsumerState<SubtitleStudioScreen> {
  String _style = 'bordered';
  double _size = 4.0;
  String _position = 'bottom';
  String _font = 'Sans';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final theme = Theme.of(context);

    if (project == null) {
      return EmptyState(
        icon: Icons.closed_caption_outlined,
        title: 'No project selected',
        message: 'Open a project to generate and style subtitles.',
        actionLabel: 'Go to import',
        onAction: () => context.go(GoRoutes.movieImport),
      );
    }

    final script = project.script;
    final cueCount = script?.scenes.length ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          'Subtitle Studio',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        const DemoBanner(
          text:
              'Subtitle timing/edit/import/export use the tested SRT engine. '
              'Animated styles render only when a real renderer is wired — the '
              'style choices below are recorded for the export pipeline.',
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Generated subtitles',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                script == null
                    ? 'No recap script yet — generate one in Recap Script first.'
                    : '$cueCount cues from the recap script '
                          '(${project.subtitleLanguage}).',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CompactActionButton(
                      icon: Icons.closed_caption_outlined,
                      label: 'Convert script → cue list',
                      active: true,
                      onPressed: script == null
                          ? null
                          : () async {
                              final path = await controller.exportSubtitles();
                              if (path != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Exported SRT: $path'),
                                  ),
                                );
                              }
                            },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Animated subtitle style',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final style in const [
                    'flat',
                    'bordered',
                    'background',
                    'glow',
                    'pop-in',
                  ])
                    ChoiceChip(
                      label: Text(style),
                      selected: _style == style,
                      onSelected: (_) => setState(() => _style = style),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Font',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              DropdownButton<String>(
                value: _font,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'Sans', child: Text('Sans')),
                  DropdownMenuItem(value: 'Serif', child: Text('Serif')),
                  DropdownMenuItem(value: 'Mono', child: Text('Mono')),
                ],
                onChanged: (v) => setState(() => _font = v ?? 'Sans'),
              ),
              Text(
                'Size',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 8,
                      divisions: 7,
                      value: _size,
                      label: '${_size.round()}',
                      onChanged: (v) => setState(() => _size = v),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${_size.round()}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                'Position',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final pos in const ['bottom', 'top', 'center'])
                    ChoiceChip(
                      label: Text(pos),
                      selected: _position == pos,
                      onSelected: (_) => setState(() => _position = pos),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(14),
          child: Text(
            'Timing edits (shift/drag cues) and SRT/VTT import/export live in '
            'the Subtitles feature. The style choices here are persisted with '
            'the project once export rendering is wired.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ),
      ],
    );
  }
}
