import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/time_format.dart';
import 'package:pocket_studio/core/designsystem/widgets/asset_background.dart';
import 'package:pocket_studio/core/designsystem/widgets/card_surface.dart';
import 'package:pocket_studio/core/designsystem/widgets/placeholder_thumbnail.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_status_badge.dart';
import 'package:pocket_studio/core/designsystem/widgets/section_header.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';
import 'package:pocket_studio/l10n/app_localizations.dart';

/// Home: recent work (recap + movie recap projects) + New Recap + quick tools.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(dashboardRecentProvider);
    final user = ref.watch(authStateProvider).user;
    final name = (user?.displayName?.isNotEmpty ?? false)
        ? user!.displayName!
        : (user?.email.split('@').first ?? 'there');

    final content = RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashboardRecentProvider);
        await ref.read(dashboardRecentProvider.future);
        await ref.read(movieRecapControllerProvider.notifier).load();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          _WelcomeCard(name: name, email: user?.email),
          const SizedBox(height: 16),
          PsButton.primary(
            label: 'New Recap Project',
            icon: Icons.add_rounded,
            onPressed: () => context.go(GoRoutes.movieRecap),
          ),
          const SizedBox(height: 24),
          const SectionHeader(title: 'Recent'),
          const SizedBox(height: 2),
          ..._recentBody(context, ref, recent),
          const SizedBox(height: 22),
          const SectionHeader(title: 'Quick access'),
          const SizedBox(height: 8),
          const _QuickTools(),
        ],
      ),
    );

    // Quiet cinematic backdrop behind the dashboard content; the cards keep
    // their own surfaces so text stays readable.
    return Stack(
      fit: StackFit.expand,
      children: [
        const AssetBackground(
          asset: 'assets/background/dashboard-bg.png',
          scrimOpacity: 0.28,
        ),
        content,
      ],
    );
  }

  List<Widget> _recentBody(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<DashboardRecentItem>> recent,
  ) {
    return recent.when(
      loading: () => const [SizedBox(height: 220, child: LoadingState())],
      error: (e, _) => [
        SizedBox(
          height: 240,
          child: ErrorState(
            message: 'Could not load recent projects.',
            onRetry: () => ref.refresh(dashboardRecentProvider.future),
          ),
        ),
      ],
      data: (items) {
        if (items.isEmpty) {
          return [
            SizedBox(
              height: 260,
              child: EmptyState(
                icon: Icons.video_library_outlined,
                onAction: () => context.go(GoRoutes.movieRecap),
                title: 'Nothing here yet',
                message:
                    'Start an Auto Recap or open the Editing Studio and your '
                    'projects will show up here.',
                actionLabel: 'Start a recap',
              ),
            ),
          ];
        }
        return [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 320,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 200,
            ),
            itemBuilder: (context, i) {
              final item = items[i];
              return _RecentTile(
                item: item,
                onTap: () => _openRecent(context, ref, item),
              );
            },
          ),
          const SizedBox(height: 6),
        ];
      },
    );
  }

  /// Opens the correct page for a recent item: rendered/exported goes to
  /// Render & Export; everything else lands in the Editing Studio, loading the
  /// movie recap project first so its clips/script appear on the timeline.
  void _openRecent(BuildContext context, WidgetRef ref, DashboardRecentItem item) {
    if (item.kind == DashboardRecentKind.movie) {
      ref.read(movieRecapControllerProvider.notifier).selectProject(item.id);
      context.go(GoRoutes.editor);
      return;
    }
    final page = (item.status == 'rendering' || item.status == 'exported')
        ? GoRoutes.render
        : GoRoutes.editor;
    context.go(page);
  }
}

class _QuickTools extends StatelessWidget {
  const _QuickTools();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tools = [
      (Icons.auto_awesome_rounded, l10n.quickAutoRecap, GoRoutes.recap),
      (Icons.movie_creation_outlined, l10n.quickEditingStudio, GoRoutes.editor),
      (Icons.image_outlined, l10n.quickImageEditor, GoRoutes.images),
      (Icons.history_rounded, l10n.quickRenderHistory, GoRoutes.history),
      (Icons.architecture_rounded, l10n.quickMediaEngine, GoRoutes.mediaEngine),
      (Icons.hub_outlined, l10n.quickHfModels, GoRoutes.hf),
      (Icons.key_outlined, l10n.quickApiKeys, GoRoutes.apiKeys),
      (Icons.auto_fix_high_rounded, l10n.quickMotionEffects, GoRoutes.movieEffects),
      (Icons.description_outlined, l10n.quickRecapScript, GoRoutes.movieScript),
      (Icons.movie_filter_outlined, l10n.quickRenderExport, GoRoutes.render),
    ];
    // Extent-based grid so labels never clip when the text scale grows.
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tools.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 116,
      ),
      itemBuilder: (context, i) {
        final (icon, label, route) = tools[i];
        return _QuickToolTile(icon: icon, label: label, route: route);
      },
    );
  }
}

class _QuickToolTile extends StatelessWidget {
  const _QuickToolTile({
    required this.icon,
    required this.label,
    required this.route,
  });

  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CardSurface(
      radius: 16,
      padding: const EdgeInsets.all(10),
      onTap: () => context.go(route),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.violet.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 22, color: AppColors.violetBright),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.item, required this.onTap});

  final DashboardRecentItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CardSurface(
      radius: 18,
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: PlaceholderThumbnail(
              seed: item.id.hashCode.abs(),
              label: '',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              PsStatusBadge(status: item.status),
              const Spacer(),
              Text(
                TimeFormat.relative(item.updatedAt),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 10,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Gradient welcome banner.
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.name, this.email});

  final String name;
  final String? email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF531399), Color(0xFF1A0935), Color(0xFF0D0920)],
        ),
        border: Border.all(color: AppColors.violet.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: AppColors.violet.withValues(alpha: 0.32),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome back, $name',
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            email ?? 'Create cinematic recap videos in minutes.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}