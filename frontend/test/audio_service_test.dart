import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/services/audio_service.dart';

void main() {
  test('WAV source serves the complete file without byte ranges', () async {
    final wav = Uint8List.fromList([
      0x52,
      0x49,
      0x46,
      0x46,
      1,
      2,
      3,
      4,
      0x57,
      0x41,
      0x56,
      0x45,
    ]);
    final source = BytesWavAudioSource(wav);

    final response = await source.request(8, wav.length);
    final servedBytes = await response.stream.expand((chunk) => chunk).toList();

    expect(response.rangeRequestsSupported, isFalse);
    expect(response.offset, isNull);
    expect(response.contentLength, wav.length);
    expect(servedBytes, wav);
  });
}
