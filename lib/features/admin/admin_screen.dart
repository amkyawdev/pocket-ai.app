import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/colors.dart';
import '../../shared/widgets/glow_card.dart';
import '../../shared/widgets/ps_brand.dart';

/// The authenticated user's role. In this build there is no backend that
/// issues roles, so it is always null. Wiring a backend role source (see
/// docs/auth.md) is exactly what flips the gate below to real authorization.
final currentRoleProvider = Provider<String?>((ref) => null);

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentRoleProvider);

    if (role != 'admin') {
      return _Unauthorized();
    }
    return _AdminDashboard();
  }
}

/// Real authorization gate: without an admin role the dashboard is unreachable
/// (not merely hidden behind a UI toggle).
class _Unauthorized extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.danger,
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                color: Colors.white,
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Admin access denied',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The Admin area requires a verified admin role issued by a '
              'backend. This build has no backend, so no role can be granted '
              'and Admin stays locked — access is enforced by code, not hidden. '
              'Configure a role source (see docs/auth.md) to enable it.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Admin dashboard (only reachable after the gate passes).
class _AdminDashboard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cards = [
      (Icons.memory_rounded, 'Health', 'All systems nominal (demo)'),
      (Icons.bug_report_outlined, 'Diagnostics', '3 providers • 2 services'),
      (Icons.event_note_outlined, 'Event log', 'No events recorded yet'),
      (Icons.storage_rounded, 'Storage usage', 'See Settings → Storage'),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const PsBrand(markSize: 28, subtle: true),
        const SizedBox(height: 6),
        Text(
          'Admin',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Local device control center (role-checked)',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 18),
        for (final (icon, title, detail) in cards)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlowCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(icon, color: AppColors.electricBlue, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          detail,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
