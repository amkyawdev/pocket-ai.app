import 'package:flutter/material.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';

/// Compact status chip used across Dashboards, jobs and projects.
class PsStatusBadge extends StatelessWidget {
  const PsStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      'generating' ||
      'processing' ||
      'queued' ||
      'running' => (AppColors.amber, status),
      'rendering' => (AppColors.electricBlue, 'Rendering'),
      'error' || 'rejected' => (AppColors.danger, 'Error'),
      'exported' || 'done' || 'approved' => (AppColors.aqua, _title()),
      'pending' => (AppColors.amber, 'Pending'),
      'cancelled' => (AppColors.darkTextFaint, 'Cancelled'),
      _ => (AppColors.violetBright, _title()),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String _title() =>
      status.isEmpty ? 'Ready' : status[0].toUpperCase() + status.substring(1);
}
