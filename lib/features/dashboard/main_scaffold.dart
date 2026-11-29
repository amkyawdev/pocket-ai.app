import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme/colors.dart';
import '../../shared/widgets/page_background.dart';
import '../../shared/widgets/ps_brand.dart';

/// Application shell: top bar with the page title and a bottom primary nav.
/// Child pages render below the bar.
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
        titleSpacing: 4,
        title: location == GoRoutes.dashboard
            ? const PsBrand(markSize: 26, subtle: true)
            : Text(title),
      ),
      body: PageBackground(child: child),
      bottomNavigationBar: _PrimaryNav(location: location),
    );
  }
}

/// Mobile primary destinations (Design.md navigation).
class _PrimaryNav extends StatelessWidget {
  const _PrimaryNav({required this.location});

  final String location;

  static const _destinations = <(IconData, String, String)>[
    (Icons.home_rounded, 'Dashboard', GoRoutes.dashboard),
    (Icons.movie_creation_outlined, 'Editor', GoRoutes.editor),
    (Icons.auto_awesome_rounded, 'Auto Recap', GoRoutes.movieRecap),
    (Icons.settings_outlined, 'Settings', GoRoutes.settings),
  ];

  int get _index {
    if (location.startsWith('/app/movie-')) return 2;
    if (location == GoRoutes.render) return 1;
    if (location == GoRoutes.apiKeys || location == GoRoutes.about || location == GoRoutes.docs || location == GoRoutes.admin) return 3;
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
      indicatorColor: AppColors.magenta.withValues(alpha: 0.22),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      onDestinationSelected: (i) => context.go(_destinations[i].$3),
      destinations: [
        for (final (icon, label, _) in _destinations)
          NavigationDestination(icon: Icon(icon), label: label),
      ],
    );
  }
}
