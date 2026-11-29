import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/design/breakpoints.dart';
import 'package:pocket_studio/core/designsystem/widgets/page_background.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_brand.dart';

/// Application shell — no drawer / menu bar.
/// Mobile buttons: Home, Recap AI, Editor, About.
///  - compact  : bottom NavigationBar (4 items)
///  - medium   : NavigationRail (icons)
///  - expanded : extended NavigationRail (labels)
/// Editing Studio renders chromeless (its own toolbar + back button).
class MainScaffold extends ConsumerWidget {
  const MainScaffold({
    super.key,
    required this.child,
    this.location = GoRoutes.dashboard,
  });

  final Widget child;
  final String location;

  static const _primary = <(IconData, String, String)>[
    (Icons.home_rounded, 'Home', GoRoutes.dashboard),
    (Icons.auto_awesome_rounded, 'Recap AI', GoRoutes.recap),
    (Icons.movie_creation_outlined, 'Editor', GoRoutes.editor),
    (Icons.info_outline_rounded, 'About', GoRoutes.about),
  ];

  int get _index {
    if (location == GoRoutes.editor) return 2;
    if (location == GoRoutes.about) return 3;
    if (location == GoRoutes.recap ||
        location.startsWith('/app/movie-') ||
        location == GoRoutes.render) {
      return 1;
    }
    return 0;
  }

  String get _title => switch (location) {
    GoRoutes.dashboard => 'Dashboard',
    GoRoutes.recap => 'Recap AI',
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
        titleSpacing: 16,
        title: location == GoRoutes.dashboard
            ? const PsBrand(markSize: 26, subtle: true)
            : Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go(GoRoutes.settings),
          ),
          const SizedBox(width: 4),
        ],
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
