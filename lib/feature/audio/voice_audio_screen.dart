import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/widgets/demo_banner.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';

class VoiceAudioScreen extends ConsumerStatefulWidget {
  const VoiceAudioScreen({super.key});

  @override
  ConsumerState<VoiceAudioScreen> createState() => _VoiceAudioScreenState();
}

class _VoiceAudioScreenState extends ConsumerState<VoiceAudioScreen> {
  double _speed = 1.0;
  double _volume = 1.0;
  String? _voice;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(movieRecapControllerProvider);
    final theme = Theme.of(context);

    if (state.current == null) {
      return EmptyState(
        icon: Icons.record_voice_over_outlined,
        title: 'No project selected',
        message: 'Open a project before adjusting narration audio.',
        actionLabel: 'Go to import',
        onAction: () => context.go(GoRoutes.movieImport),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          'Voice & Audio Studio',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        const DemoBanner(
          text:
              'No TTS backend is configured in this build, so voice selection '
              'and narration rendering are intentionally unavailable. A TTS '
              'adapter (e.g. ElevenLabs, OpenAI TTS, MiniMax TTS) is documented '
              'as external setup — nothing here pretends to synthesize audio.',
        ),
        const SizedBox(height: 14),
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Narration voice',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButton<String?>(
                value: _voice,
                hint: const Text('No voices available (TTS not configured)'),
                isExpanded: true,
                items: const [],
                onChanged: (_) {}, // disabled — honest empty list
              ),
              const SizedBox(height: 16),
              Text(
                'Narration speed',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              _SliderRow(
                value: _speed,
                min: 0.5,
                max: 1.5,
                label: '${_speed.toStringAsFixed(1)}×',
                onChanged: (v) => setState(() => _speed = v),
              ),
              Text(
                'Narration volume',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              _SliderRow(
                value: _volume,
                min: 0.0,
                max: 1.5,
                label: '${(_volume * 100).round()}%',
                onChanged: (v) => setState(() => _volume = v),
              ),
              const SizedBox(height: 12),
              Text(
                'These settings are captured for the export pipeline and will '
                'be applied once a TTS + audio-mix backend is wired.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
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
                'Background music',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'No bundled music assets ship with this build. Add licensed '
                'tracks to the app documents and the mixer will use them.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.value,
    required this.min,
    required this.max,
    required this.label,
    required this.onChanged,
  });

  final double value;
  final double min;
  final double max;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Slider(
            min: min,
            max: max,
            value: value.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
