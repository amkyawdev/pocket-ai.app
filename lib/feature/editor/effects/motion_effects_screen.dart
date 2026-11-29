import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/domain/project/movie_recap.dart';
import 'package:pocket_studio/core/designsystem/widgets/demo_banner.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';

/// Motion Effects Library — category tabs, effect cards, duration/intensity,
/// Add to Timeline. Only engine-supported controls are functional.
class MotionEffectsScreen extends ConsumerStatefulWidget {
  const MotionEffectsScreen({super.key});

  @override
  ConsumerState<MotionEffectsScreen> createState() =>
      _MotionEffectsScreenState();
}

class _MotionEffectsScreenState extends ConsumerState<MotionEffectsScreen> {
  int _tab = 0;
  double _intensity = 0.7;
  double _duration = 2.0;

  static const _categories = <(String, String)>[
    ('basic', 'Basic'),
    ('cinematic', 'Cinematic'),
    ('transitions', 'Transitions'),
    ('typography', 'Typography'),
    ('subtitle', 'Subtitle'),
  ];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(movieRecapControllerProvider);
    final controller = ref.read(movieRecapControllerProvider.notifier);
    final project = state.current;
    final theme = Theme.of(context);

    if (project == null) {
      return EmptyState(
        icon: Icons.auto_fix_high_rounded,
        title: 'No project selected',
        message: 'Open a movie recap project to apply motion effects.',
        actionLabel: 'Go to recap',
        onAction: () => context.go(GoRoutes.movieRecap),
      );
    }

    final category = _categories[_tab].$1;
    final effects = MotionEffectPreset.all
        .where((e) => e.category == category)
        .toList();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              Text(
                'Motion Effects',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${project.effects.length} applied to this project.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 10),
              const DemoBanner(
                text:
                    'Effect choices are saved with this project. Preview, '
                    'timeline application and video rendering are not available yet.',
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _categories.length; i++) ...[
                      PsCompactTool(
                        icon: _catIcon(_categories[i].$1),
                        label: _categories[i].$2,
                        active: _tab == i,
                        onPressed: () => setState(() => _tab = i),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.1,
                children: [
                  for (final e in effects)
                    PsEffectCard(
                      label: e.label,
                      description: e.description,
                      selected: project.effects.contains(e.id),
                      onToggle: () => controller.toggleEffect(e.id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              PsGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Duration and intensity controls are not saved yet.',
                        style: theme.textTheme.bodySmall),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Duration',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${_duration.toStringAsFixed(1)}s',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.electricBlueBright,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      min: 0.5,
                      max: 8.0,
                      divisions: 15,
                      value: _duration,
                      label: '${_duration.toStringAsFixed(1)}s',
                      onChanged: null,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Intensity',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${(_intensity * 100).round()}%',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.electricBlueBright,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      min: 0.1,
                      max: 1.0,
                      value: _intensity,
                      label: '${(_intensity * 100).round()}%',
                      onChanged: null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: PsButton.primary(
              label: 'Continue to Editor',
              icon: Icons.arrow_forward_rounded,
              onPressed: () => context.go(GoRoutes.editor),
            ),
          ),
        ),
      ],
    );
  }

  static IconData _catIcon(String c) => switch (c) {
    'basic' => Icons.crop_free_rounded,
    'cinematic' => Icons.movie_filter_outlined,
    'transitions' => Icons.compare_arrows_rounded,
    'typography' => Icons.text_fields_rounded,
    _ => Icons.closed_caption_outlined,
  };
}
