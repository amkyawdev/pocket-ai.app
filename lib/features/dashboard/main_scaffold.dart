import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/widgets/page_background.dart';
import '../../shared/widgets/ps_brand.dart';

/// Application shell: top bar (menu / brand / settings), shared drawer, and a
/// demo-mode email-verification banner. Child pages render below the bar.
class MainScaffold extends ConsumerWidget {
  const MainScaffold({
    super.key,
    required this.child,
    this.location = GoRoutes.dashboard,
  });

  final Widget child;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);

    final title = switch (location) {
      GoRoutes.dashboard => 'Dashboard',
      GoRoutes.recap => 'Generate Recap',
      GoRoutes.movieRecap => 'Automatic Movie Recap',
      GoRoutes.movieImport => 'Video Import',
      GoRoutes.movieAnalysis => 'Movie Analysis',
      GoRoutes.movieScript => 'Recap Script Generator',
      GoRoutes.movieVoice => 'Voice & Audio Studio',
      GoRoutes.movieSubtitles => 'Subtitle Studio',
      GoRoutes.movieEffects => 'Motion Effects Library',
      GoRoutes.movieAutoEngine => 'Automatic Editing Engine',
      GoRoutes.editor => 'Editing Studio',
      GoRoutes.subtitles => 'Subtitles',
      GoRoutes.render => 'Render',
      GoRoutes.apiKeys => 'API Keys & Recap Model',
      GoRoutes.settings => 'Settings',
      GoRoutes.about => 'About',
      GoRoutes.admin => 'Admin',
      GoRoutes.docs => 'Docs',
      _ => 'Pocket Studio',
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        titleSpacing: 4,
        title: location == GoRoutes.dashboard
            ? const PsBrand(markSize: 26, subtle: true)
            : Text(title),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go(GoRoutes.settings),
          ),
          const SizedBox(width: 6),
        ],
      ),
      drawer: _AppDrawer(userEmail: auth.user?.email),
      body: PageBackground(
        child: Column(
          children: [
            if (auth.isAuthenticated &&
                auth.user != null &&
                !auth.user!.emailVerified &&
                auth.user!.isDemo)
              _VerifyEmailBanner(userEmail: auth.user!.email),
            Expanded(child: child),
          ],
        ),
      ),
      bottomNavigationBar: _PrimaryNav(location: location),
    );
  }
}

/// Mobile primary destinations (Design.md navigation).
class _PrimaryNav extends StatelessWidget {
  const _PrimaryNav({required this.location});

  final String location;

  static const _destinations = <(IconData, String, String)>[
    (Icons.dashboard_outlined, 'Dashboard', GoRoutes.dashboard),
    (Icons.theaters_outlined, 'Movie Recap', GoRoutes.movieRecap),
    (Icons.movie_creation_outlined, 'Editor', GoRoutes.editor),
    (Icons.movie_filter_outlined, 'Render', GoRoutes.render),
    (Icons.settings_outlined, 'Settings', GoRoutes.settings),
  ];

  int get _index {
    for (var i = 0; i < _destinations.length; i++) {
      if (location.startsWith(_destinations[i].$3)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: _index,
      height: 64,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkSurface.withValues(alpha: 0.96)
          : AppColors.lightSurface,
      indicatorColor: AppColors.violet.withValues(alpha: 0.28),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      onDestinationSelected: (i) => context.go(_destinations[i].$3),
      destinations: [
        for (final (icon, label, _) in _destinations)
          NavigationDestination(icon: Icon(icon), label: label),
      ],
    );
  }
}

/// Drawer with all primary destinations.
class _AppDrawer extends ConsumerWidget {
  const _AppDrawer({this.userEmail});

  final String? userEmail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = <(IconData, String, String)>[
      (Icons.dashboard_outlined, 'Dashboard', GoRoutes.dashboard),
      (Icons.auto_awesome_rounded, 'Generate Recap', GoRoutes.recap),
      (Icons.theaters_outlined, 'Automatic Movie Recap', GoRoutes.movieRecap),
      (
        Icons.precision_manufacturing_outlined,
        'Movie Auto Engine',
        GoRoutes.movieAutoEngine,
      ),
      (Icons.movie_creation_outlined, 'Manual Editing', GoRoutes.editor),
      (Icons.movie_filter_outlined, 'Render', GoRoutes.render),
      (Icons.subtitles_outlined, 'Subtitles', GoRoutes.subtitles),
      (Icons.key_outlined, 'API Keys & Recap Model', GoRoutes.apiKeys),
      (Icons.settings_outlined, 'Settings', GoRoutes.settings),
      (Icons.info_outline_rounded, 'About', GoRoutes.about),
      (Icons.admin_panel_settings_outlined, 'Admin', GoRoutes.admin),
      (Icons.menu_book_outlined, 'Docs', GoRoutes.docs),
    ];

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PsBrand(markSize: 30),
                  if (userEmail != null) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.violet,
                          child: Icon(
                            Icons.person_outline,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            userEmail!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (final (icon, label, route) in items)
                    _DrawerItem(icon: icon, label: label, route: route),
                ],
              ),
            ),
            const Divider(height: 1),
            _DrawerItem(
              icon: Icons.logout_rounded,
              label: 'Log out',
              route: null,
              danger: true,
              onTap: () async {
                Navigator.of(context).pop();
                await ref.read(authStateProvider.notifier).logout();
              },
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Pocket Studio v0.1.0',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends ConsumerWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.route,
    this.danger = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? route;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).matchedLocation;
    final selected = route != null && location == route;
    final color = danger
        ? AppColors.danger
        : selected
        ? AppColors.electricBlue
        : Theme.of(context).colorScheme.onSurface;

    return ListTile(
      dense: true,
      leading: Icon(icon, size: 21, color: color),
      title: Text(label, style: TextStyle(color: color)),
      trailing: selected
          ? Icon(Icons.chevron_right_rounded, color: color, size: 20)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      selected: selected,
      selectedTileColor: AppColors.electricBlue.withValues(alpha: 0.10),
      onTap:
          onTap ??
          () {
            Navigator.of(context).pop();
            if (route != null) context.go(route!);
          },
    );
  }
}

class _VerifyEmailBanner extends ConsumerWidget {
  const _VerifyEmailBanner({required this.userEmail});

  final String userEmail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Container(
      color: AppColors.amber.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(
            Icons.mark_email_unread_outlined,
            size: 18,
            color: AppColors.amber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verify your email ($userEmail)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.amber,
                  ),
                ),
                Text(
                  'Demo build has no email backend — use "Simulate verification".',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () =>
                ref.read(authStateProvider.notifier).markEmailVerified(),
            child: const Text('Simulate'),
          ),
        ],
      ),
    );
  }
}
