import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/l10n/app_localizations.dart';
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

  List<(IconData, String, String)> _primaryFor(AppLocalizations l10n) => [
    (Icons.home_rounded, l10n.navHome, GoRoutes.dashboard),
    (Icons.auto_awesome_rounded, l10n.navRecap, GoRoutes.recap),
    (Icons.movie_creation_outlined, l10n.navEditor, GoRoutes.editor),
    (Icons.info_outline_rounded, l10n.navAbout, GoRoutes.about),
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

  String _titleFor(AppLocalizations l10n) => switch (location) {
    GoRoutes.dashboard => l10n.titleDashboard,
    GoRoutes.recap => l10n.titleRecap,
    GoRoutes.movieRecap => 'Automatic Movie Recap',
    GoRoutes.movieImport => 'Video Import',
    GoRoutes.movieAnalysis => 'Movie Analysis',
    GoRoutes.movieScript => 'Recap Script Generator',
    GoRoutes.movieVoice => 'Voice & Audio Studio',
    GoRoutes.movieSubtitles => 'Subtitle Studio',
    GoRoutes.movieEffects => 'Motion Effects Library',
    GoRoutes.movieAutoEngine => 'Automatic Editing Engine',
    GoRoutes.render => 'Render & Export',
    GoRoutes.editor => l10n.titleEditor,
    GoRoutes.images => l10n.titleImageEditor,
    GoRoutes.history => l10n.titleHistory,
    GoRoutes.apiKeys => 'API Keys & Models',
    GoRoutes.settings => l10n.titleSettings,
    GoRoutes.about => 'About',
    GoRoutes.admin => 'Admin',
    GoRoutes.docs => 'Docs',
    _ => 'Pocket Studio',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final primary = _primaryFor(l10n);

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
            : Text(_titleFor(l10n), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: l10n.titleSettings,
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
                  onDestinationSelected: (i) => context.go(primary[i].$3),
                  destinations: [
                    for (final (icon, label, _) in primary)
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
              onDestinationSelected: (i) => context.go(primary[i].$3),
              destinations: [
                for (final (icon, label, _) in primary)
                  NavigationDestination(icon: Icon(icon), label: label),
              ],
            )
          : null,
    );
  }
}
