import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/feature/history/render_history_repository.dart';
import 'package:pocket_studio/l10n/app_localizations.dart';

/// Dedicated, durable render history for **all** export engines (FFmpeg and
/// native Media3). Read-only list with refresh + delete.
class RenderHistoryScreen extends ConsumerStatefulWidget {
  const RenderHistoryScreen({super.key});

  @override
  ConsumerState<RenderHistoryScreen> createState() =>
      _RenderHistoryScreenState();
}

class _RenderHistoryScreenState extends ConsumerState<RenderHistoryScreen> {
  List<RenderHistoryEntry> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final entries = await ref.read(renderHistoryRepositoryProvider).list();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _delete(RenderHistoryEntry entry) async {
    await ref.read(renderHistoryRepositoryProvider).delete(entry.jobId);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.back,
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go(GoRoutes.dashboard),
              ),
              Expanded(
                child: Text(
                  l10n.titleHistory,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(Icons.history_rounded, color: AppColors.violetBright),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_entries.isEmpty)
            GlowCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.inbox_outlined, size: 34),
                  const SizedBox(height: 10),
                  Text(
                    l10n.historyEmptyTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.historyEmptyBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Align(
              alignment: Alignment.centerRight,
              child: CompactActionButton(
                icon: Icons.refresh_rounded,
                label: l10n.refresh,
                onPressed: _load,
              ),
            ),
            const SizedBox(height: 8),
            for (final entry in _entries) ...[
              _HistoryCard(entry: entry, onDelete: () => _delete(entry)),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entry, required this.onDelete});

  final RenderHistoryEntry entry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final color = switch (entry.status) {
      RenderHistoryEntry.statusDone => AppColors.aqua,
      RenderHistoryEntry.statusError => AppColors.danger,
      RenderHistoryEntry.statusCancelled => AppColors.amber,
      _ => AppColors.electricBlueBright,
    };
    final engine = entry.config['engine'] as String? ??
        (entry.config['preset'] != null ? 'ffmpeg' : 'media3');
    final when = entry.finishedAt ?? entry.createdAt;
    return PsGlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.circle, size: 8, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.inputRef,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  entry.status.toUpperCase(),
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                engine.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.violetBright,
                ),
              ),
              const Spacer(),
              Text(
                _timeLabel(when),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          if (entry.outputPath != null) ...[
            const SizedBox(height: 4),
            Text(
              entry.outputPath!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.electricBlueBright,
              ),
            ),
          ],
          if (entry.error != null) ...[
            const SizedBox(height: 4),
            Text(
              entry.error!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: CompactActionButton(
              icon: Icons.delete_outline_rounded,
              label: l10n.delete,
              onPressed: onDelete,
            ),
          ),
        ],
      ),
    );
  }

  static String _timeLabel(DateTime? t) {
    if (t == null) return '';
    final local = t.toLocal();
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} ${local.hour.toString().padLeft(2, '0')}:$mm';
  }
}