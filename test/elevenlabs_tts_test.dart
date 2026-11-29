import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_studio/media/audio-processing/elevenlabs_tts.dart';

void main() {
  test('mp3 returns raw audio bytes and sends the key header', () async {
    final svc = ElevenLabsTtsService(
      httpClient: MockClient((req) async {
        expect(req.headers['xi-api-key'], 'k');
        expect(req.url.queryParameters['output_format'], 'mp3_44100_128');
        return http.Response.bytes([1, 2, 3, 4], 200);
      }),
    );
    final bytes = await svc.synthesize(
      apiKey: 'k',
      voiceId: 'v',
      text: 'hi',
      format: 'mp3',
    );
    expect(bytes, [1, 2, 3, 4]);
  });

  test('wav requests PCM and wraps a RIFF header', () async {
    final svc = ElevenLabsTtsService(
      httpClient: MockClient((req) async {
        expect(req.url.queryParameters['output_format'], 'pcm_22050');
        return http.Response.bytes([9, 9, 9, 9], 200);
      }),
    );
    final bytes = await svc.synthesize(
      apiKey: 'k',
      voiceId: 'v',
      text: 'hi',
      format: 'wav',
    );
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(bytes.length, 44 + 4);
  });

  test('non-2xx surfaces an error', () async {
    final svc = ElevenLabsTtsService(
      httpClient: MockClient((req) async => http.Response('nope', 401)),
    );
    expect(
      () => svc.synthesize(
        apiKey: 'k',
        voiceId: 'v',
        text: 'hi',
        format: 'mp3',
      ),
      throwsA(isA<Exception>()),
    );
  });
}
