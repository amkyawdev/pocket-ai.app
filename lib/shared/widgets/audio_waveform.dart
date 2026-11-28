import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/colors.dart';

/// Lightweight waveform visualization derived deterministically from a seed.
/// Used on narration/audio tracks; it is a visualization, not an analysis.
class AudioWaveform extends StatelessWidget {
  const AudioWaveform({
    super.key,
    this.seed = 1,
    this.height = 24,
    this.bars = 28,
    this.color = AppColors.pink,
  });

  final int seed;
  final double height;
  final int bars;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final rng = math.Random(seed);
    final amplitudes = List<double>.generate(bars, (_) {
      final v = rng.nextDouble();
      // Shaped like speech: mostly low with occasional peaks.
      return (0.25 + 0.75 * v * v).clamp(0.15, 1.0);
    });
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final a in amplitudes)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.55 + 0.45 * a),
                  borderRadius: BorderRadius.circular(2),
                ),
                height: height * a,
                alignment: Alignment.center,
              ),
            ),
        ],
      ),
    );
  }
}
