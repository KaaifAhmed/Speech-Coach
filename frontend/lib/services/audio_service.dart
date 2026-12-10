import 'dart:async';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

/// Handles microphone audio capture and AI audio playback.
class AudioService {
  AudioService({AudioRecorder? recorder, AudioPlayer? player})
    : _recorder = recorder,
      _player = player;

  AudioRecorder? _recorder;
  AudioPlayer? _player;
  StreamSubscription<Uint8List>? _micSub;
  Future<void> _playbackQueue = Future<void>.value();

  AudioRecorder get _audioRecorder => _recorder ??= AudioRecorder();
  AudioPlayer get _audioPlayer => _player ??= AudioPlayer();

  Future<void> startRecording(void Function(Uint8List chunk) onChunk) async {
    final stream = await _audioRecorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _micSub = stream.listen(onChunk);
  }

  Future<void> stopRecording() async {
    if (_recorder != null && await _audioRecorder.isRecording()) {
      await _audioRecorder.stop();
    }
    await _micSub?.cancel();
    _micSub = null;
  }

  Future<void> playBytes(Uint8List bytes) {
    final playback = _playbackQueue.then((_) async {
      final player = _audioPlayer;
      await player.stop();
      await player.setAudioSource(
        _BytesAudioSource(bytes),
        initialPosition: Duration.zero,
      );
      await player.play();
    });
    _playbackQueue = playback.catchError((Object _) {});
    return playback;
  }

  void dispose() {
    _micSub?.cancel();
    _recorder?.dispose();
    _player?.dispose();
  }
}

class _BytesAudioSource extends StreamAudioSource {
  _BytesAudioSource(this._bytes);
  final Uint8List _bytes;

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final s = start ?? 0;
    final e = end ?? _bytes.length;
    return StreamAudioResponse(
      sourceLength: _bytes.length,
      contentLength: e - s,
      offset: s,
      stream: Stream.value(_bytes.sublist(s, e)),
      contentType: 'audio/wav',
    );
  }
}
