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
import '../features/movie_recap/auto_edit_engine_screen.dart';
import '../features/movie_recap/movie_analysis_screen.dart';
import '../features/movie_recap/motion_effects_screen.dart';
import '../features/movie_recap/movie_recap_home_screen.dart';
import '../features/movie_recap/movie_script_screen.dart';
import '../features/movie_recap/movie_video_import_screen.dart';
import '../features/movie_recap/subtitle_studio_screen.dart';
import '../features/movie_recap/voice_audio_screen.dart';
import '../features/editor/editor_screen.dart';
import '../features/hf/hf_screen.dart';
import '../features/media_engine/media_engine_screen.dart';
import '../features/recap/generate_recap_screen.dart';
import '../features/render/render_screen.dart';
import '../features/settings/settings_screen.dart';
import '../shared/models/movie_recap.dart';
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
  static const movieRecap = '/app/movie-recap';
  static const movieImport = '/app/movie-import';
  static const movieAnalysis = '/app/movie-analysis';
  static const movieScript = '/app/movie-script';
  static const movieVoice = '/app/movie-voice';
  static const movieSubtitles = '/app/movie-subtitles';
  static const movieEffects = '/app/movie-effects';
  static const movieAutoEngine = '/app/movie-autoengine';

  static const editor = '/app/editor';
  static const render = '/app/render';
  static const mediaEngine = '/app/media-engine';
  static const hf = '/app/hf';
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
            path: GoRoutes.movieRecap,
            builder: (context, state) => const MovieRecapHomeScreen(),
          ),
          GoRoute(
            path: GoRoutes.movieImport,
            builder: (context, state) => const MovieVideoImportScreen(),
          ),
          GoRoute(
            path: GoRoutes.movieAnalysis,
            builder: (context, state) => const MovieAnalysisScreen(),
          ),
          GoRoute(
            path: GoRoutes.movieScript,
            builder: (context, state) => const MovieScriptScreen(),
          ),
          GoRoute(
            path: GoRoutes.movieVoice,
            builder: (context, state) => const VoiceAudioScreen(),
          ),
          GoRoute(
            path: GoRoutes.movieSubtitles,
            builder: (context, state) => const SubtitleStudioScreen(),
          ),
          GoRoute(
            path: GoRoutes.movieEffects,
            builder: (context, state) => const MotionEffectsScreen(),
          ),
          GoRoute(
            path: GoRoutes.movieAutoEngine,
            builder: (context, state) => const AutoEditEngineScreen(),
          ),
          GoRoute(
            path: GoRoutes.editor,
            builder: (context, state) => const EditorScreen(),
          ),
          GoRoute(
            path: GoRoutes.render,
            builder: (context, state) => RenderScreen(
              editorProject: state.extra is MovieRecapProject
                  ? state.extra as MovieRecapProject
                  : null,
            ),
          ),
          GoRoute(
            path: GoRoutes.mediaEngine,
            builder: (context, state) => const MediaEngineScreen(),
          ),
          GoRoute(
            path: GoRoutes.hf,
            builder: (context, state) => const HfScreen(),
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
