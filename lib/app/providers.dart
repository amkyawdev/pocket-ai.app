import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pocket_studio/core/common/errors/app_exception.dart';
import 'package:pocket_studio/core/common/security/secret_vault.dart';
import 'package:pocket_studio/core/filesystem/file_locations.dart';
import 'package:pocket_studio/core/database/json_file_store.dart';
import 'package:pocket_studio/core/datastore/settings_store.dart';
import 'package:pocket_studio/core/common/security/token_store.dart';
import 'package:pocket_studio/feature/settings/data/admin_users_repository.dart';
import 'package:pocket_studio/feature/settings/data/api_key_repository.dart';
import 'package:pocket_studio/feature/authentication/data/auth_repository.dart';
import 'package:pocket_studio/feature/authentication/data/cloudflare_auth_repository.dart';
import 'package:pocket_studio/domain/project/movie_recap_repository.dart';
import 'package:pocket_studio/domain/project/project_repository.dart';
import 'package:pocket_studio/feature/history/render_history_repository.dart';
import 'package:pocket_studio/feature/subtitles/subtitle_repository.dart';
import 'package:pocket_studio/feature/audio/tts_repository.dart';
import 'package:pocket_studio/feature/settings/api_keys/api_keys_controller.dart';
import 'package:pocket_studio/feature/subtitles/hf/hf_translation_controller.dart';
import 'package:pocket_studio/feature/subtitles/hf/hf_tts_controller.dart';
import 'package:pocket_studio/feature/rendering/media_engine/media_engine_controller.dart';
import 'package:pocket_studio/feature/editor/recap/movie_recap_controller.dart';
import 'package:pocket_studio/feature/editor/recap_generator/recap_controller.dart';
import 'package:pocket_studio/feature/rendering/render_controller.dart';
import 'package:pocket_studio/feature/subtitles/subtitles_controller.dart';
import 'package:pocket_studio/domain/timeline/timeline_controller.dart';
import 'package:pocket_studio/core/network/hf/hf_client.dart';
import 'package:pocket_studio/media/subtitle-engine/hf_translation_service.dart';
import 'package:pocket_studio/media/audio-processing/hf_tts_service.dart';
import 'package:pocket_studio/media/transformer/media_engine_channel.dart';
import 'package:pocket_studio/domain/usecases/recap_service.dart';
import 'package:pocket_studio/media/render-engine/ffmpeg_render_service.dart';
import 'package:pocket_studio/media/render-engine/render_service.dart' hide RenderController;
import 'package:pocket_studio/media/subtitle-engine/subtitle_overlay_repository.dart';
import 'package:pocket_studio/media/subtitle-engine/translation_service.dart';
import 'package:pocket_studio/media/audio-processing/elevenlabs_tts.dart';
import 'package:pocket_studio/domain/project/project.dart';
import 'package:pocket_studio/core/model/user.dart';

/// The experimental native media engine (Media3) is opt-in at build time, as
/// documented in the README. When it is off, the bridge is not used.
const bool kMediaEngineEnabled = bool.fromEnvironment('EXPERIMENTAL_MEDIA3');

/// Overridden in `main()` with the real [SharedPreferences] instance.
final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('prefsProvider not overridden'),
);

final vaultProvider = Provider<SecretVault>((ref) => SecretVault());

final locationsProvider = Provider<FileLocations>((ref) => FileLocations());

final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => SettingsStore(ref.watch(prefsProvider)),
);

final jsonStoreProvider = Provider<JsonFileStore>(
  (ref) => JsonFileStore(() => ref.read(locationsProvider).documents()),
);

// ---- Repositories & services ---------------------------------------------
/// Uses the Cloudflare Auth worker (Telegram-gated registration) when a
/// `--dart-define=CF_AUTH_URL=https://<worker>.workers.dev` is provided at
/// build/run time; otherwise the on-device demo backend is used.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  const cfUrl = String.fromEnvironment('CF_AUTH_URL');
  if (cfUrl.isNotEmpty) {
    return CloudflareAuthRepository(
      baseUrl: cfUrl,
      tokenStore: VaultTokenStore(ref.watch(vaultProvider)),
      prefs: ref.watch(prefsProvider),
    );
  }
  return LocalDemoAuthRepository(ref.watch(vaultProvider));
});

final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => ProjectRepository(ref.watch(jsonStoreProvider)),
);

final apiKeyRepositoryProvider = Provider<ApiKeyRepository>(
  (ref) =>
      ApiKeyRepository(ref.watch(vaultProvider), ref.watch(jsonStoreProvider)),
);

/// Admin user listing, wired to the same worker as auth. Authorization is
/// enforced server-side against the signed-in session — no key is embedded in
/// the app.
final adminUsersRepositoryProvider = Provider<AdminUsersRepository>((ref) {
  const cfUrl = String.fromEnvironment('CF_AUTH_URL');
  return AdminUsersRepository(
    baseUrl: cfUrl,
    tokens: VaultTokenStore(ref.watch(vaultProvider)),
  );
});

final adminUsersProvider = FutureProvider.autoDispose<List<AdminUser>>((ref) {
  return ref.read(adminUsersRepositoryProvider).listUsers();
});

// ---- Dashboard recent -----------------------------------------------------
enum DashboardRecentKind { recap, movie }

class DashboardRecentItem {
  const DashboardRecentItem({
    required this.id,
    required this.title,
    required this.status,
    required this.updatedAt,
    required this.kind,
  });

  final String id;
  final String title;
  final String status;
  final DateTime updatedAt;
  final DashboardRecentKind kind;
}

/// Merges both project stores (recap + automatic movie recap) so the dashboard
/// "Recent" list reflects everything the user has actually worked on.
final dashboardRecentProvider = FutureProvider<List<DashboardRecentItem>>(
  (ref) async {
    final projects = await ref.read(projectRepositoryProvider).list();
    final movieRepo = MovieRecapRepository(ref.watch(jsonStoreProvider));
    final movies = await movieRepo.list();
    final items = <DashboardRecentItem>[
      for (final p in projects)
        DashboardRecentItem(
          id: p.id,
          title: p.title,
          status: p.status,
          updatedAt: p.updatedAt,
          kind: DashboardRecentKind.recap,
        ),
      for (final movie in movies)
        DashboardRecentItem(
          id: movie.id,
          title: movie.title,
          status: movie.status.isNotEmpty ? movie.status : 'draft',
          updatedAt: movie.updatedAt ?? movie.createdAt ?? DateTime.now(),
          kind: DashboardRecentKind.movie,
        ),
    ];
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  },
);

final subtitleRepositoryProvider = Provider<SubtitleRepository>(
  (ref) => SubtitleRepository(ref.watch(locationsProvider)),
);

/// ElevenLabs TTS: key + voice-id storage and the real TTS client.
final ttsRepositoryProvider = Provider<TtsRepository>(
  (ref) =>
      TtsRepository(ref.watch(vaultProvider), ref.watch(jsonStoreProvider)),
);

final elevenLabsTtsProvider = Provider<ElevenLabsTtsService>(
  (ref) => ElevenLabsTtsService(),
);

final renderServiceProvider = Provider<RenderService>(
  (ref) => FfmpegRenderService(),
);

// ---- Native media engine (Media3, experimental) ---------------------------
final mediaEngineChannelProvider = Provider<MediaEngineChannel>(
  (ref) => MediaEngineChannel(),
);

final renderHistoryRepositoryProvider = Provider<RenderHistoryRepository>(
  (ref) => RenderHistoryRepository(ref.watch(jsonStoreProvider)),
);

/// Durable subtitle overlay/style storage (per project).
final subtitleOverlayRepositoryProvider = Provider<SubtitleOverlayRepository>(
  (ref) => SubtitleOverlayRepository(ref.watch(jsonStoreProvider)),
);

final mediaEngineControllerProvider =
    StateNotifierProvider.autoDispose<MediaEngineController, MediaEngineUiState>(
      (ref) => MediaEngineController(
        api: ref.watch(mediaEngineChannelProvider),
        history: ref.watch(renderHistoryRepositoryProvider),
        locations: ref.watch(locationsProvider),
      ),
    );

// ---- Hugging Face provider (translation + TTS via backend proxy) ----------
/// The app talks to the Pocket Studio worker (`HF_BACKEND_URL`); the worker
/// holds the server-side `HF_TOKEN` secret. No token ever reaches the app.
final hfClientProvider = Provider<HfClient>(
  (ref) => HfClient(baseUrl: HfClient.configuredBackendUrl),
);

final hfTranslationServiceProvider = Provider<HfTranslationService>(
  (ref) => HfTranslationService(client: ref.watch(hfClientProvider)),
);

final hfTtsServiceProvider = Provider<HfTtsService>(
  (ref) => HfTtsService(client: ref.watch(hfClientProvider)),
);

final hfTranslationControllerProvider =
    StateNotifierProvider.autoDispose<HfTranslationController, HfTranslationState>(
      (ref) => HfTranslationController(
        service: ref.watch(hfTranslationServiceProvider),
        locations: ref.watch(locationsProvider),
      ),
    );

final hfTtsControllerProvider =
    StateNotifierProvider.autoDispose<HfTtsController, HfTtsState>(
      (ref) => HfTtsController(
        service: ref.watch(hfTtsServiceProvider),
        locations: ref.watch(locationsProvider),
      ),
    );

final recapServiceProvider = Provider<RecapService>(
  (ref) => RecapService(
    apiKeys: ref.watch(apiKeyRepositoryProvider),
    settings: ref.watch(settingsStoreProvider),
  ),
);

final translationServiceProvider = Provider<SubtitleTranslationService>(
  (ref) =>
      SubtitleTranslationService(apiKeys: ref.watch(apiKeyRepositoryProvider)),
);

/// Recent recap projects (list state is surfaced via AsyncValue).
final projectsProvider = FutureProvider<List<Project>>((ref) async {
  return ref.read(projectRepositoryProvider).list();
});

/// Generate Recap flow controller (auto-disposed when the screen closes).
final recapControllerProvider =
    StateNotifierProvider.autoDispose<RecapController, RecapState>(
      (ref) => RecapController(
        recapService: ref.watch(recapServiceProvider),
        projects: ref.watch(projectRepositoryProvider),
        locations: ref.watch(locationsProvider),
        store: ref.watch(jsonStoreProvider),
      ),
    );

/// Subtitles flow controller.
final subtitlesControllerProvider =
    StateNotifierProvider.autoDispose<SubtitlesController, SubtitlesState>(
      (ref) => SubtitlesController(
        repository: ref.watch(subtitleRepositoryProvider),
        translation: ref.watch(translationServiceProvider),
      ),
    );

/// Render/export controller.
final renderControllerProvider =
    StateNotifierProvider.autoDispose<RenderController, RenderState>(
      (ref) => RenderController(
        renderService: ref.watch(renderServiceProvider),
        locations: ref.watch(locationsProvider),
        history: ref.watch(renderHistoryRepositoryProvider),
      ),
    );

/// API keys & recap model controller.
final apiKeysControllerProvider =
    StateNotifierProvider<ApiKeysController, ApiKeysState>(
      (ref) =>
          ApiKeysController(repository: ref.watch(apiKeyRepositoryProvider)),
    );

/// Automatic Movie Recap module controller.
final movieRecapControllerProvider =
    StateNotifierProvider<MovieRecapController, MovieRecapUiState>(
      (ref) => MovieRecapController(
        repository: MovieRecapRepository(ref.watch(jsonStoreProvider)),
        recapService: ref.watch(recapServiceProvider),
        subtitleRepository: ref.watch(subtitleRepositoryProvider),
        renderService: ref.watch(renderServiceProvider),
        locations: ref.watch(locationsProvider),
      ),
    );

// ---- Auth state -----------------------------------------------------------
enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.error,
    this.busy = false,
  });

  final AuthStatus status;
  final PsUser? user;
  final String? error;
  final bool busy;

  bool get isAuthenticated => status == AuthStatus.authenticated;

  AuthState copyWith({
    AuthStatus? status,
    PsUser? user,
    String? error,
    bool? busy,
    bool clearError = false,
  }) => AuthState(
    status: status ?? this.status,
    user: user ?? this.user,
    error: clearError ? null : (error ?? this.error),
    busy: busy ?? this.busy,
  );
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._auth)
    : super(const AuthState(status: AuthStatus.unknown)) {
    _restore();
  }

  final AuthRepository _auth;

  Future<void> _restore() async {
    try {
      final user = await _auth.currentUser();
      state = user == null
          ? const AuthState(status: AuthStatus.unauthenticated)
          : AuthState(status: AuthStatus.authenticated, user: user);
    } catch (_) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final user = await _auth.register(
        email: email,
        password: password,
        displayName: displayName,
      );
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(busy: false, error: _message(e));
      return false;
    }
  }

  Future<bool> login({required String email, required String password}) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final user = await _auth.login(email: email, password: password);
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(busy: false, error: _message(e));
      return false;
    }
  }

  Future<void> logout() async {
    await _auth.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Marks email verified (demo). Clears the acknowledge flag.
  Future<void> markEmailVerified() async {
    final user = state.user;
    if (user == null) return;
    final verified = await _auth.markEmailVerified(user);
    state = state.copyWith(user: verified);
  }

  Future<bool> sendPasswordReset({required String email}) async {
    await _auth.sendPasswordReset(email: email);
    return true;
  }

  Future<void> deleteAccount() async {
    final user = state.user;
    if (user == null) return;
    await _auth.deleteAccount(user);
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  // Demo mode flag: the LocalDemoAuthRepository marks users as demo.
  bool get isDemoAccount => state.user?.isDemo ?? false;

  static String _message(Object e) =>
      e is AppException ? e.message : 'Something went wrong. Please retry.';
}

final authStateProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref.watch(authRepositoryProvider)),
);

// ---- Theme & settings -----------------------------------------------------
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._settings) : super(_resolve(_settings.themeMode));

  final SettingsStore _settings;

  void set(ThemeMode mode) {
    state = mode;
    _settings.setThemeMode(mode.name);
  }

  static ThemeMode _resolve(String m) => switch (m) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) => ThemeModeController(ref.watch(settingsStoreProvider)),
);

/// Interface locale (`system`, `en`, `my`), persisted. Drives `MaterialApp.locale`
/// so the app can switch between English and Myanmar at runtime.
class LocaleController extends StateNotifier<Locale?> {
  LocaleController(this._settings) : super(_resolve(_settings.locale));

  final SettingsStore _settings;

  void set(String code) {
    _settings.setLocale(code);
    state = _resolve(code);
  }

  static Locale? _resolve(String code) => switch (code) {
    'en' => const Locale('en'),
    'my' => const Locale('my'),
    _ => null,
  };
}

final localeProvider = StateNotifierProvider<LocaleController, Locale?>(
  (ref) => LocaleController(ref.watch(settingsStoreProvider)),
);

/// Editor session: created when a recap script is opened for manual editing.
final editorSessionProvider = StateProvider<TimelineController?>((ref) => null);
