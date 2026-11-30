import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/theme.dart';

/// Pocket Studio root widget. Encapsulates theme, localization and the router.
class PocketStudioApp extends ConsumerWidget {
  const PocketStudioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Pocket Studio',
      debugShowCheckedModeBanner: false,
      theme: buildPsTheme(dark: false),
      darkTheme: buildPsTheme(dark: true),
      themeMode: themeMode,
      locale: locale,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('my'),
        Locale('es'),
        Locale('fr'),
        Locale('id'),
        Locale('th'),
      ],
    );
  }
}
