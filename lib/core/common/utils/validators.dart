import 'package:flutter/foundation.dart';

/// Input validation helpers shared by auth, recap sources and settings forms.
///
/// Validation is intentionally strict where it prevents surprising provider
/// errors (empty keys, malformed emails) and lenient enough to remain usable.
@immutable
class FieldResult {
  const FieldResult._(this.isValid, this.error);
  const FieldResult.valid() : this._(true, null);
  const FieldResult.invalid(String error) : this._(false, error);

  final bool isValid;
  final String? error;
}

final RegExp _emailRe = RegExp(
  r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$",
);

final RegExp _youtubeRe = RegExp(
  r'^(https?://)?(www\.)?(youtube\.com|youtu\.be)/.*',
  caseSensitive: false,
);

final RegExp _tiktokRe = RegExp(
  r'^(https?://)?(www\.)?(vm\.tiktok\.com|tiktok\.com)/.*',
  caseSensitive: false,
);

class Validators {
  Validators._();

  static FieldResult email(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty)
      return const FieldResult.invalid('အီးမေးလ် ထည့်ရန် လိုအပ်ပါသည်။');
    if (value.length > 254) {
      return const FieldResult.invalid('အီးမေးလ် ရှည်လွန်းနေပါသည်။');
    }
    if (!_emailRe.hasMatch(value)) {
      return const FieldResult.invalid('မှန်ကန်သော အီးမေးလ် ထည့်ပါ။');
    }
    return const FieldResult.valid();
  }

  static FieldResult password(String? input) {
    final value = input ?? '';
    if (value.isEmpty) {
      return const FieldResult.invalid('စကားဝှက် ထည့်ရန် လိုအပ်ပါသည်။');
    }
    if (value.length < 8) {
      return const FieldResult.invalid(
        'စကားဝှက်သည် အနည်းဆုံး ၈ လုံး ရှိရပါမည်။',
      );
    }
    if (value.length > 128) {
      return const FieldResult.invalid(
        'စကားဝှက်သည် အများဆုံး ၁၂၈ လုံး ဖြစ်ရပါမည်။',
      );
    }
    return const FieldResult.valid();
  }

  static FieldResult confirmPassword(String? input, String password) {
    if (input == null || input.isEmpty) {
      return const FieldResult.invalid('စကားဝှက်ကို အတည်ပြုပေးပါ။');
    }
    if (input != password) {
      return const FieldResult.invalid('စကားဝှက်များ မကိုက်ညီပါ။');
    }
    return const FieldResult.valid();
  }

  static FieldResult notEmpty(String? input, {String label = 'This field'}) {
    final value = input?.trim() ?? '';
    if (value.isEmpty)
      return FieldResult.invalid('$label ထည့်ရန် လိုအပ်ပါသည်။');
    return const FieldResult.valid();
  }

  /// Recognizes YouTube watch/shorts links. [isTiktok] mirrors the behaviour
  /// for TikTok URLs. Non-URL strings are treated as invalid sources.
  static FieldResult sourceUrl(String? input, {required bool isTiktok}) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) {
      return const FieldResult.invalid(
        'Paste a video URL or choose a local file.',
      );
    }
    final pattern = isTiktok ? _tiktokRe : _youtubeRe;
    if (!pattern.hasMatch(value)) {
      return FieldResult.invalid(
        isTiktok
            ? 'That does not look like a TikTok URL (tiktok.com or vm.tiktok.com).'
            : 'That does not look like a YouTube URL (youtube.com or youtu.be).',
      );
    }
    return const FieldResult.valid();
  }

  /// A loose, safe check that the given value is a plausible API key.
  static FieldResult apiKey(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) {
      return const FieldResult.invalid(
        'Paste the API key provided by the provider.',
      );
    }
    if (value.length < 8) {
      return const FieldResult.invalid('That key looks too short.');
    }
    if (value.contains(RegExp(r'\s'))) {
      return const FieldResult.invalid('API keys must not contain spaces.');
    }
    return const FieldResult.valid();
  }
}
