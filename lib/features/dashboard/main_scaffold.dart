import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/design/breakpoints.dart';
import '../../shared/widgets/page_background.dart';
import '../../shared/widgets/ps_brand.dart';

/// Application shell. Responsive (Design.md):
///  - compact  : top bar + bottom NavigationBar + drawer
///  - medium   : top bar + NavigationRail (icons) + drawer
///  - expanded : top bar + extended NavigationRail (labels) + drawer
/// The Editing Studio renders chromeless (its own top bar / nav).
class MainScaffold extends ConsumerWidget {
  const MainScaffold({
    super.key,
    required this.child,
    this.location = GoRoutes.dashboard,
  });

  final Widget child;
  final String location;

  static const _primary = <(IconData, String, String)>[
    (Icons.home_rounded, 'Dashboard', GoRoutes.dashboard),
    (Icons.movie_creation_outlined, 'Editor', GoRoutes.editor),
    (Icons.auto_awesome_rounded, 'Auto Recap', GoRoutes.movieRecap),
    (Icons.settings_outlined, 'Settings', GoRoutes.settings),
  ];

  static const _secondary = <(IconData, String, String)>[
    (Icons.video_library_outlined, 'Projects', GoRoutes.recap),
    (Icons.subtitles_outlined, 'Subtitle Studio', GoRoutes.movieSubtitles),
    (Icons.auto_fix_high_rounded, 'Motion Effects', GoRoutes.movieEffects),
    (Icons.movie_filter_outlined, 'Render & Export', GoRoutes.render),
    (Icons.key_outlined, 'API Keys & Models', GoRoutes.apiKeys),
    (Icons.info_outline_rounded, 'About', GoRoutes.about),
    (Icons.menu_book_outlined, 'Docs', GoRoutes.docs),
  ];

  int get _index {
    if (location.startsWith('/app/movie-')) return 2;
    if (location == GoRoutes.render) return 1;
    if (location == GoRoutes.apiKeys ||
        location == GoRoutes.about ||
        location == GoRoutes.docs ||
        location == GoRoutes.admin) {
      return 3;
    }
    for (var i = 0; i < _primary.length; i++) {
      if (location.startsWith(_primary[i].$3)) return i;
    }
    return 0;
  }

  String get _title => switch (location) {
    GoRoutes.dashboard => 'Dashboard',
    GoRoutes.recap => 'Projects',
    GoRoutes.movieRecap => 'Automatic Movie Recap',
    GoRoutes.movieImport => 'Video Import',
    GoRoutes.movieAnalysis => 'Movie Analysis',
    GoRoutes.movieScript => 'Recap Script Generator',
    GoRoutes.movieVoice => 'Voice & Audio Studio',
    GoRoutes.movieSubtitles => 'Subtitle Studio',
    GoRoutes.movieEffects => 'Motion Effects Library',
    GoRoutes.movieAutoEngine => 'Automatic Editing Engine',
    GoRoutes.render => 'Render & Export',
    GoRoutes.apiKeys => 'API Keys & Models',
    GoRoutes.settings => 'Settings',
    GoRoutes.about => 'About',
    GoRoutes.admin => 'Admin',
    GoRoutes.docs => 'Docs',
    _ => 'Pocket Studio',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    // Editing Studio: chromeless — the screen provides its own toolbar.
    if (location == GoRoutes.editor) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: PageBackground(child: child),
      );
    }

    final bp = Breakpoints.of(context);
    final isCompact = bp == PsBreakpoint.compact;

    final content = isCompact
        ? PageBackground(child: child)
        : PageBackground(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Breakpoints.maxContentWidth,
                ),
                child: child,
              ),
            ),
          );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Open menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        titleSpacing: 0,
        title: location == GoRoutes.dashboard
            ? const PsBrand(markSize: 26, subtle: true)
            : Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          const _SoonAction(icon: Icons.search_rounded, label: 'Search'),
          const _SoonAction(
            icon: Icons.notifications_none_rounded,
            label: 'Notifications',
          ),
          IconButton(
            tooltip: 'Profile & settings',
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () => context.go(GoRoutes.settings),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go(GoRoutes.settings),
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: _AppDrawer(
        primary: _primary,
        secondary: _secondary,
        location: location,
      ),
      body: isCompact
          ? content
          : Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  labelType: NavigationRailLabelType.none,
                  extended: bp == PsBreakpoint.expanded,
                  minExtendedWidth: 196,
                  backgroundColor:
                      theme.colorScheme.surface.withValues(alpha: 0.6),
                  indicatorColor:
                      theme.colorScheme.primary.withValues(alpha: 0.22),
                  onDestinationSelected: (i) => context.go(_primary[i].$3),
                  destinations: [
                    for (final (icon, label, _) in _primary)
                      NavigationRailDestination(
                        icon: Icon(icon),
                        label: Text(label, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            ),
      bottomNavigationBar: isCompact
          ? NavigationBar(
              selectedIndex: _index,
              height: 64,
              backgroundColor:
                  theme.colorScheme.surface.withValues(alpha: 0.96),
              indicatorColor:
                  theme.colorScheme.primary.withValues(alpha: 0.22),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) => context.go(_primary[i].$3),
              destinations: [
                for (final (icon, label, _) in _primary)
                  NavigationDestination(icon: Icon(icon), label: label),
              ],
            )
          : null,
    );
  }
}

/// A visually present but honestly-disabled action (no fake functionality).
class _SoonAction extends StatelessWidget {
  const _SoonAction({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '$label — coming soon',
      child: IconButton(
        icon: Icon(
          icon,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.35),
        ),
        onPressed: null,
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({
    required this.primary,
    required this.secondary,
    required this.location,
  });

  final List<(IconData, String, String)> primary;
  final List<(IconData, String, String)> secondary;
  final String location;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: PsBrand(markSize: 30),
            ),
            const Divider(height: 1),
            for (final (icon, label, route) in [...primary, ...secondary])
              ListTile(
                dense: true,
                leading: Icon(icon, size: 20),
                title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                selected: location == route,
                onTap: () {
                  Navigator.of(context).pop();
                  context.go(route);
                },
              ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Pocket Studio',
                style: TextStyle(fontSize: 11, color: AppColors.darkTextFaint),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
