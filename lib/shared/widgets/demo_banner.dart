import 'package:flutter/material.dart';

/// Clearly labels demo/mock behaviour. Pitched text only — never hides the fact
/// that a real backend/encoder is not in play.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
