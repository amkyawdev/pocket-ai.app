// Design.md component system — reusable, token-driven widgets.
import 'package:flutter/material.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/widgets/placeholder_thumbnail.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_status_badge.dart';

/// Section header with optional trailing action.
class PsSectionHeader extends StatelessWidget {
  const PsSectionHeader({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

/// Glass surface card (subtle border, rounded 16).
class PsGlassCard extends StatelessWidget {
  const PsGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.brightness == Brightness.dark
        ? AppColors.darkSurface.withValues(alpha: 0.92)
        : AppColors.lightSurface;
    final card = Container(
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color:
              (theme.brightness == Brightness.dark
                      ? AppColors.darkOutline
                      : AppColors.lightOutline)
                  .withValues(alpha: 0.8),
        ),
      ),
      padding: padding,
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: card,
      ),
    );
  }
}

/// Compact tool button (icon + label).
class PsCompactTool extends StatelessWidget {
  const PsCompactTool({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = active ? Colors.white : theme.colorScheme.onSurface;
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Material(
        color: active
            ? AppColors.violet
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Progress indicator with stage label.
class PsProcessingIndicator extends StatelessWidget {
  const PsProcessingIndicator({
    super.key,
    required this.progress,
    required this.label,
  });
  final double progress;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${(progress * 100).round()}%',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.electricBlueBright,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progress.clamp(0, 1),
          minHeight: 7,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }
}

/// Project card: thumbnail, title, duration/date, status badge, overflow.
class PsProjectCard extends StatelessWidget {
  const PsProjectCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.seed,
    this.icon = Icons.movie_creation_outlined,
    this.onTap,
    this.onOverflow,
  });
  final String title;
  final String subtitle;
  final String status;
  final int seed;
  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onOverflow;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PsGlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            PlaceholderThumbnail(
              width: 76,
              height: 56,
              seed: seed,
              icon: icon,
              label: '',
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      PsStatusBadge(status: status),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.more_vert_rounded, size: 18),
              onPressed: onOverflow,
            ),
          ],
        ),
      ),
    );
  }
}

/// Effect card (name + state + apply).
class PsEffectCard extends StatelessWidget {
  const PsEffectCard({
    super.key,
    required this.label,
    required this.description,
    required this.selected,
    required this.onToggle,
  });
  final String label;
  final String description;
  final bool selected;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? AppColors.violet.withValues(alpha: 0.22)
          : theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppColors.darkActiveBorder
                  : theme.dividerColor.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.auto_fix_high_rounded,
                    size: 16,
                    color: selected
                        ? AppColors.electricBlueBright
                        : AppColors.violetBright,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 10.5,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
