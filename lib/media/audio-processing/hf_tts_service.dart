import 'package:pocket_studio/core/network/hf/hf_client.dart';
import 'package:pocket_studio/core/network/hf/hf_errors.dart';
import 'package:pocket_studio/media/subtitle-engine/hf/hf_models.dart';
import 'package:pocket_studio/core/network/hf/hf_retry_policy.dart';

/// Text-to-speech adapter. Supports only the languages each model actually
/// supports (e.g. mms-tts-mya is Burmese-only); speed/voice are enabled only
/// when the model advertises support. No model guarantees — quality and
/// availability must be verified on a device against a real inference route.
class HfTtsService {
  HfTtsService({required this.client, HfRetryPolicy? retry})
    : _retry = retry ?? const HfRetryPolicy();

  final HfInferenceTransport client;
  final HfRetryPolicy _retry;

  Future<HfAudio> synthesize({
    required HfModelSpec model,
    required String text,
    HfLanguage? language,
    double? speed,
    String? voice,
    bool Function()? isCancelled,
  }) async {
    if (model.task != HfTask.textToSpeech) {
      throw const HfException(
        HfErrorKind.invalidConfig,
        'Selected model is not a text-to-speech model.',
      );
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const HfException(HfErrorKind.invalidConfig, 'Text is empty.');
    }
    if (trimmed.length > model.maxInputChars) {
      throw HfException(
        HfErrorKind.inputTooLarge,
        'Text exceeds the ${model.maxInputChars} character limit for this model.',
      );
    }

    final parameters = <String, dynamic>{};
    if (language != null) {
      parameters['language'] = language.iso6393;
    }
    if (speed != null) {
      if (!model.supportsSpeed) {
        throw HfException(
          HfErrorKind.invalidConfig,
          '${model.id} does not support speed control.',
        );
      }
      parameters['speed'] = speed;
    }
    if (voice != null) {
      if (!model.supportsVoice) {
        throw HfException(
          HfErrorKind.invalidConfig,
          '${model.id} does not support voice selection.',
        );
      }
      parameters['voice'] = voice;
    }

    final res = await _retry.run(
      () => client.infer(
        model: model.id,
        inputs: trimmed,
        parameters: parameters.isEmpty ? null : parameters,
        accept: 'audio/mpeg, audio/wav',
      ),
      isCancelled: isCancelled,
    );
    if (!res.isAudio || res.bytes.isEmpty) {
      throw HfException(
        HfErrorKind.upstreamRejected,
        '${model.id} did not return audio (content-type: ${res.contentType}).',
      );
    }
    return HfAudio(bytes: res.bytes, mimeType: res.contentType);
  }
}