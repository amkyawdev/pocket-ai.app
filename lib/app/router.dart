import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/forgot_password_screen.dart';
import '../features/auth/get_started_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/admin/admin_screen.dart';
import '../features/about/about_screen.dart';
import '../features/api_keys/api_keys_screen.dart';
import '../features/dashboard/main_scaffold.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/docs/docs_screen.dart';
import '../features/editor/editor_screen.dart';
import '../features/recap/generate_recap_screen.dart';
import '../features/render/render_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/subtitles/subtitles_screen.dart';
import 'providers.dart';

/// Root route names used by drawer / navigation.
abstract class GoRoutes {
  GoRoutes._();

  static const auth = '/auth';
  static const register = '/auth/register';
  static const login = '/auth/login';
  static const forgot = '/auth/forgot';

  static const dashboard = '/app/dashboard';
  static const recap = '/app/recap';
  static const editor = '/app/editor';
  static const subtitles = '/app/subtitles';
  static const render = '/app/render';
  static const apiKeys = '/app/api-keys';
  static const settings = '/app/settings';
  static const about = '/app/about';
  static const admin = '/app/admin';
  static const docs = '/app/docs';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, __) => refresh.value++);

  return GoRouter(
    initialLocation: GoRoutes.dashboard,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final location = state.matchedLocation;

      // While session state is unknown, keep showing the splash screen.
      if (auth.status == AuthStatus.unknown) return null;

      final insideApp = location.startsWith('/app');
      if (auth.status == AuthStatus.unauthenticated && insideApp) {
        return GoRoutes.login;
      }
      if (auth.status == AuthStatus.authenticated &&
          (location == '/' ||
              location == '/auth' ||
              location.startsWith('/auth'))) {
        return GoRoutes.dashboard;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const GetStartedScreen()),
      GoRoute(
        path: GoRoutes.auth,
        builder: (context, state) => const GetStartedScreen(),
      ),
      GoRoute(
        path: GoRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: GoRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: GoRoutes.forgot,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            MainScaffold(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: GoRoutes.dashboard,
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: GoRoutes.recap,
            builder: (context, state) => const GenerateRecapScreen(),
          ),
          GoRoute(
            path: GoRoutes.editor,
            builder: (context, state) => const EditorScreen(),
          ),
          GoRoute(
            path: GoRoutes.subtitles,
            builder: (context, state) => const SubtitlesScreen(),
          ),
          GoRoute(
            path: GoRoutes.render,
            builder: (context, state) => const RenderScreen(),
          ),
          GoRoute(
            path: GoRoutes.apiKeys,
            builder: (context, state) => const ApiKeysScreen(),
          ),
          GoRoute(
            path: GoRoutes.settings,
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: GoRoutes.about,
            builder: (context, state) => const AboutScreen(),
          ),
          GoRoute(
            path: GoRoutes.admin,
            builder: (context, state) => const AdminScreen(),
          ),
          GoRoute(
            path: GoRoutes.docs,
            builder: (context, state) => const DocsScreen(),
          ),
        ],
      ),
    ],
  );
});
