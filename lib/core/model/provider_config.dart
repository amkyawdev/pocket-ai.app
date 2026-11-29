/// Provider identifiers supported by the app.
class PsProviders {
  PsProviders._();

  static const openai = 'openai';
  static const gemini = 'gemini';
  static const anthropic = 'anthropic';
  static const minimax = 'minimax';
  static const groq = 'groq';

  static const all = [openai, gemini, anthropic, minimax, groq];

  static String label(String id) {
    switch (id) {
      case openai:
        return 'OpenAI';
      case gemini:
        return 'Gemini';
      case anthropic:
        return 'Claude (Anthropic)';
      case minimax:
        return 'MiniMax';
      case groq:
        return 'Groq';
      default:
        return id;
    }
  }
}

/// A provider entry in the API Keys screen.
class ProviderConfig {
  const ProviderConfig({
    required this.id,
    required this.providerId,
    required this.model,
    this.hasKey = false,
    this.lastTest,
    this.lastTestOk,
    this.keyHint,
  });

  final String id;
  final String providerId;
  final String model;
  final bool hasKey;
  final DateTime? lastTest;
  final bool? lastTestOk;
  final String? keyHint;

  String get label => PsProviders.label(providerId);

  ProviderConfig copyWith({
    bool? hasKey,
    DateTime? lastTest,
    bool? lastTestOk,
    String? keyHint,
  }) => ProviderConfig(
    id: id,
    providerId: providerId,
    model: model,
    hasKey: hasKey ?? this.hasKey,
    lastTest: lastTest ?? this.lastTest,
    lastTestOk: lastTestOk ?? this.lastTestOk,
    keyHint: keyHint ?? this.keyHint,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'providerId': providerId,
    'model': model,
    'hasKey': hasKey,
    'lastTest': lastTest?.toIso8601String(),
    'lastTestOk': lastTestOk,
    'keyHint': keyHint,
  };

  static ProviderConfig fromJson(Map<String, dynamic> json) => ProviderConfig(
    id: json['id'] as String,
    providerId: json['providerId'] as String,
    model: json['model'] as String? ?? '',
    hasKey: json['hasKey'] as bool? ?? false,
    lastTest: DateTime.tryParse(json['lastTest'] as String? ?? ''),
    lastTestOk: json['lastTestOk'] as bool?,
    keyHint: json['keyHint'] as String?,
  );
}

/// Catalog of models offered per provider. User-chosen, never hardcoded keys.
class ProviderModels {
  ProviderModels._();

  static const Map<String, List<String>> catalog = {
    PsProviders.openai: ['gpt-4o-mini', 'gpt-4o', 'gpt-4.1-mini', 'gpt-4.1'],
    PsProviders.gemini: [
      'gemini-2.0-flash',
      'gemini-2.5-flash',
      'gemini-2.5-pro',
      'gemini-2.5-flash-lite',
    ],
    PsProviders.anthropic: [
      'claude-3-5-haiku-latest',
      'claude-3-5-sonnet-latest',
      'claude-3-7-sonnet-latest',
      'claude-sonnet-4-5',
    ],
    PsProviders.minimax: ['MiniMax-Text-01'],
    PsProviders.groq: [
      'llama-3.3-70b-versatile',
      'llama-3.1-8b-instant',
      'openai/gpt-oss-120b',
    ],
  };

  static List<String> forProvider(String providerId) =>
      catalog[providerId] ?? const [];

  static String defaultModel(String providerId) =>
      forProvider(providerId).isEmpty ? '' : forProvider(providerId).first;
}
