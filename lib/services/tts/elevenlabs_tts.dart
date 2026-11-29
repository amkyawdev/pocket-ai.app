import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// ElevenLabs text-to-speech client (real HTTP call).
///
/// POST /v1/text-to-speech/{voiceId} with the `xi-api-key` header. MP3 uses
/// `output_format=mp3_44100_128`; WAV requests raw PCM and wraps a standard
/// 44-byte RIFF/WAVE header. The key is only sent in this request header.
class ElevenLabsTtsService {
  ElevenLabsTtsService({http.Client? httpClient, String? baseUrl})
    : _http = httpClient ?? http.Client(),
      _base = (baseUrl ?? 'https://api.elevenlabs.io').replaceAll(
        RegExp(r'/+$'),
        '',
      );

  final http.Client _http;
  final String _base;

  static const modelId = 'eleven_multilingual_v2';

  Future<File> synthesizeToFile({
    required String apiKey,
    required String voiceId,
    required String text,
    required Directory dir,
    required String format, // 'mp3' | 'wav'
    String fileName = 'tts',
  }) async {
    final bytes = await synthesize(
      apiKey: apiKey,
      voiceId: voiceId,
      text: text,
      format: format,
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = fileName.replaceAll(RegExp(r'[^\w\- ]'), '_').trim();
    final file = File('${dir.path}/$safe.${format == 'wav' ? 'wav' : 'mp3'}');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<Uint8List> synthesize({
    required String apiKey,
    required String voiceId,
    required String text,
    required String format,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw const FormatException('ElevenLabs API key is missing.');
    }
    if (voiceId.trim().isEmpty) {
      throw const FormatException('Voice ID is missing.');
    }
    if (text.trim().isEmpty) {
      throw const FormatException('No text to synthesize.');
    }
    final wav = format.toLowerCase() == 'wav';
    final outputFormat = wav ? 'pcm_22050' : 'mp3_44100_128';
    final uri = Uri.parse(
      '$_base/v1/text-to-speech/${voiceId.trim()}?output_format=$outputFormat',
    );
    final res = await _http
        .post(
          uri,
          headers: {
            'xi-api-key': apiKey.trim(),
            'Content-Type': 'application/json',
            'Accept': wav ? 'audio/wav' : 'audio/mpeg',
          },
          body: jsonEncode({
            'text': text,
            'model_id': modelId,
            'voice_settings': {'stability': 0.5, 'similarity_boost': 0.75},
          }),
        )
        .timeout(const Duration(seconds: 60));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final body = res.body.length > 300
          ? res.body.substring(0, 300)
          : res.body;
      throw Exception('ElevenLabs HTTP ${res.statusCode}: $body');
    }
    final bytes = res.bodyBytes;
    return wav ? _wrapWavPcm16(bytes, 22050) : bytes;
  }

  static Uint8List _wrapWavPcm16(Uint8List pcm, int sampleRate) {
    const channels = 1;
    const bits = 16;
    final byteRate = sampleRate * channels * bits ~/ 8;
    final blockAlign = channels * bits ~/ 8;
    final dataLen = pcm.length;
    final header = ByteData(44);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        header.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    header.setUint32(4, 36 + dataLen, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bits, Endian.little);
    ascii(36, 'data');
    header.setUint32(40, dataLen, Endian.little);

    final out = Uint8List(44 + dataLen);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + dataLen, pcm);
    return out;
  }
}
