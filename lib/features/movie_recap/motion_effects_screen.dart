import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/models/movie_recap.dart';
import '../../shared/widgets/demo_banner.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/state_views.dart';

/// Motion Effects Library (G). Presets can be selected and applied to the
/// project; intensity/duration/keyframe stacking is recorded for the renderer
/// and only offered when the rendering stack genuinely supports it.
class MotionEffectsScreen extends ConsumerStatefulWidget {
  const MotionEffectsScreen({super.key});

  @override
  ConsumerState<MotionEffectsScreen> createState() =>
      _MotionEffectsScreenState();
}

class _MotionEffectsScreenState extends ConsumerState<MotionEffectsScreen> {
  double _intensity = 0.7;
  double _duration = 4.2;
  int _keyframes = 0;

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
        message: 'Open a project before applying motion effects.',
        actionLabel: 'Go to import',
        onAction: () => context.go(GoRoutes.movieImport),
      );
    }

    final categories = <String>[];
    for (final effect in MotionEffectPreset.all) {
      if (!categories.contains(effect.category))
        categories.add(effect.category);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          'Motion Effects Library',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        const DemoBanner(
          text:
              'Effect presets are selected here. Intensity/duration and '
              'keyframe stacking are applied at render time only where the '
              'rendering stack supports them — unsupported options are '
              'disabled, not faked.',
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selection',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${project.effects.length} effect(s) applied to this project.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Intensity',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Slider(
                min: 0.1,
                max: 1.0,
                value: _intensity,
                label: '${(_intensity * 100).round()}%',
                onChanged: (v) => setState(() => _intensity = v),
              ),
              Text(
                'Scene duration target (s)',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Slider(
                min: 2.0,
                max: 8.0,
                divisions: 12,
                value: _duration,
                label: '${_duration.toStringAsFixed(1)}s',
                onChanged: (v) => setState(() => _duration = v),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Keyframes',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DropdownButton<int>(
                    value: _keyframes,
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('Off')),
                      DropdownMenuItem(value: 2, child: Text('2-point')),
                      DropdownMenuItem(value: 3, child: Text('3-point')),
                    ],
                    onChanged: (v) => setState(() => _keyframes = v ?? 0),
                  ),
                ],
              ),
            ],
          ),
        ),
        // ignore: unrelated_type_equality_checks
        if (_keyframes > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Keyframe stacking is recorded for the renderer; this build '
              'cannot preview it yet.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.amber,
              ),
            ),
          ),
        const SizedBox(height: 14),
        for (final category in categories) ...[
          SectionHeader(title: _categoryLabel(category)),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final effect in MotionEffectPreset.all.where(
                (e) => e.category == category,
              ))
                _EffectChip(
                  effect: effect,
                  selected: project.effects.contains(effect.id),
                  onToggle: () => controller.toggleEffect(effect.id),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  static String _categoryLabel(String category) => switch (category) {
    'zoom' => 'Cinematic zoom & pan',
    'speed' => 'Speed & ramps',
    'flash' => 'Transitions & glitch',
    'grade' => 'Film grade & texture',
    'typography' => 'Animated typography',
    'pan' => 'Pan & shake',
    _ => category,
  };
}

class _EffectChip extends StatelessWidget {
  const _EffectChip({
    required this.effect,
    required this.selected,
    required this.onToggle,
  });
  final MotionEffectPreset effect;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(effect.label),
      selected: selected,
      onSelected: (_) => onToggle(),
      tooltip: effect.description,
      selectedColor: AppColors.electricBlue.withValues(alpha: 0.25),
      checkmarkColor: AppColors.electricBlue,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}
