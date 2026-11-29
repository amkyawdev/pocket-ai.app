import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/feature/settings/data/api_key_repository.dart';
import 'package:pocket_studio/core/network/providers/provider_client.dart';
import 'package:pocket_studio/core/model/provider_config.dart';

class ApiKeysState {
  const ApiKeysState({
    this.configs = const [],
    this.loading = true,
    this.testingId,
    this.savingId,
    this.message,
    this.error,
  });

  final List<ProviderConfig> configs;
  final bool loading;
  final String? testingId;
  final String? savingId;
  final String? message;
  final String? error;

  ApiKeysState copyWith({
    List<ProviderConfig>? configs,
    bool? loading,
    String? testingId,
    bool clearTesting = false,
    String? savingId,
    String? message,
    bool clearMessage = false,
    String? error,
    bool clearError = false,
  }) => ApiKeysState(
    configs: configs ?? this.configs,
    loading: loading ?? this.loading,
    testingId: clearTesting ? null : (testingId ?? this.testingId),
    savingId: savingId ?? this.savingId,
    message: clearMessage ? null : (message ?? this.message),
    error: clearError ? null : (error ?? this.error),
  );
}

class ApiKeysController extends StateNotifier<ApiKeysState> {
  ApiKeysController({required ApiKeyRepository repository})
    : _repo = repository,
      super(const ApiKeysState()) {
    load();
  }

  final ApiKeyRepository _repo;

  Future<void> load() async {
    final configs = await _repo.configs();
    state = ApiKeysState(configs: configs, loading: false);
  }

  Future<bool> saveKey(
    String providerId,
    String apiKey, {
    String? model,
    String? groupId,
  }) async {
    state = state.copyWith(
      savingId: providerId,
      clearError: true,
      clearMessage: true,
    );
    try {
      await _repo.setKey(providerId, apiKey, model: model, groupId: groupId);
      await load();
      state = state.copyWith(
        savingId: null,
        message: '${PsProviders.label(providerId)} key saved securely.',
      );
      return true;
    } catch (_) {
      state = state.copyWith(
        savingId: null,
        error: 'Could not save the key. Try again.',
      );
      return false;
    }
  }

  Future<void> setModel(String providerId, String model) async {
    await _repo.setModel(providerId, model);
    await load();
  }

  Future<void> test(String providerId) async {
    final key = await _repo.keyFor(providerId);
    state = state.copyWith(
      testingId: providerId,
      clearError: true,
      clearMessage: true,
    );
    if (key == null) {
      state = state.copyWith(
        testingId: null,
        error: 'No key saved for ${PsProviders.label(providerId)} yet.',
      );
      return;
    }
    final client = ProviderClient.forId(providerId);
    final extraHeaders = providerId == PsProviders.minimax
        ? {'MiniMax-Group-Id': await _repo.groupIdFor(providerId) ?? ''}
        : null;
    final result = await client.testConnection(key, extraHeaders: extraHeaders);
    await _repo.recordTest(providerId, result.ok, result.message);
    await load();
    state = state.copyWith(
      testingId: null,
      message: result.ok
          ? '${PsProviders.label(providerId)}: ${result.message}'
          : '${PsProviders.label(providerId)} test failed: ${result.message}',
    );
  }

  Future<void> removeKey(String providerId) async {
    await _repo.removeKey(providerId);
    await load();
    state = state.copyWith(
      message:
          'Removed ${PsProviders.label(providerId)} key from secure storage.',
    );
  }
}
