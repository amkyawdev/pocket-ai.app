import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/feature/settings/data/admin_users_repository.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_brand.dart';

/// Admin page — read-only registry of users stored in the Cloudflare worker's
/// D1 `users` table. Reachable by deep link; the worker gate is `ADMIN_API_KEY`.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final users = ref.watch(adminUsersProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const PsBrand(markSize: 28, subtle: true),
        const SizedBox(height: 8),
        Text(
          'Admin',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Registered users (read-only, from the auth worker)',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 16),
        users.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _AdminMessage(
            icon: Icons.cloud_off_outlined,
            message: 'Users can’t be loaded: $error',
          ),
          data: (list) => list.isEmpty
              ? const _AdminMessage(
                  icon: Icons.people_outline,
                  message: 'No registered users yet.',
                )
              : _UsersTable(users: list),
        ),
      ],
    );
  }
}

/// Header strip + horizontally scrollable user table with the requested
/// columns: No | Date | Name | Approve/Reject | Active.
class _UsersTable extends StatelessWidget {
  const _UsersTable({required this.users});

  final List<AdminUser> users;

  static final _dateFmt = DateFormat('yyyy-MM-dd HH:mm');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${users.length} user${users.length == 1 ? '' : 's'}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.visibility_outlined,
                size: 15,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 4),
              Text(
                'Read only',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder(
                horizontalInside: BorderSide(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                ),
                verticalInside: BorderSide(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                ),
              ),
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: AppColors.violet.withValues(alpha: 0.10),
                  ),
                  children: const [
                    _HeaderCell('No'),
                    _HeaderCell('Date'),
                    _HeaderCell('Name'),
                    _HeaderCell('Approve / Reject'),
                    _HeaderCell('Active'),
                  ],
                ),
                for (var i = 0; i < users.length; i++)
                  _row(theme, i, users[i]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TableRow _row(ThemeData theme, int index, AdminUser user) {
    final createdAt = user.createdAt;
    return TableRow(
      children: [
        _Cell(child: Text('${index + 1}')),
        _Cell(
          child: Text(
            createdAt == null ? '—' : _dateFmt.format(createdAt),
          ),
        ),
        _Cell(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.name.isEmpty ? user.email : user.name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (user.name.isNotEmpty)
                Text(
                  user.email,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
            ],
          ),
        ),
        _Cell(child: _StatusBadge(status: user.status)),
        _Cell(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              user.isActive ? '🟢' : '⚪',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Cell(
      child: Text(
        label,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: child,
    );
  }
}

/// Colored pill for the pending / approved / rejected states.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'approved' => ('APPROVED', AppColors.aqua),
      'rejected' => ('REJECTED', AppColors.danger),
      _ => ('PENDING', AppColors.amber),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _AdminMessage extends StatelessWidget {
  const _AdminMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(icon, size: 34, color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}