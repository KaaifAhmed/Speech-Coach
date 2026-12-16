import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

/// Handles microphone audio capture and AI audio playback.
class AudioService {
  AudioService({AudioRecorder? recorder, AudioPlayer? player})
    : _recorder = recorder,
      _player = player;

  AudioRecorder? _recorder;
  AudioPlayer? _player;
  AudioSession? _audioSession;
  bool _audioSessionConfigured = false;
  StreamSubscription<Uint8List>? _micSub;
  Future<void> _playbackQueue = Future<void>.value();
  int _playbackGeneration = 0;
  final ValueNotifier<double> audioLevel = ValueNotifier<double>(0.0);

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

  Future<void> playBytes(
    Uint8List bytes, {
    void Function()? onPlaybackStarted,
  }) {
    final generation = _playbackGeneration;
    final playback = _playbackQueue.then((_) async {
      if (generation != _playbackGeneration) return;
      final player = _audioPlayer;
      await player.stop();
      if (generation != _playbackGeneration) return;
      await _preparePlaybackSession();
      await player.setAudioSource(
        BytesWavAudioSource(bytes),
        initialPosition: Duration.zero,
      );
      StreamSubscription<PlayerState>? playbackStateSubscription;
      if (onPlaybackStarted != null) {
        var notified = false;
        playbackStateSubscription = player.playerStateStream.listen((state) {
          if (!notified &&
              state.playing &&
              state.processingState == ProcessingState.ready) {
            notified = true;
            onPlaybackStarted();
          }
        });
      }
      Timer? levelTimer;
      levelTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        audioLevel.value = _sampleRmsAt(bytes, player.position);
      });
      try {
        await player.play();
      } finally {
        levelTimer.cancel();
        audioLevel.value = 0.0;
        await playbackStateSubscription?.cancel();
      }
    });
    _playbackQueue = playback.catchError((Object _) {});
    return playback;
  }

  Future<void> waitForPlayback() => _playbackQueue;

  double _sampleRmsAt(Uint8List bytes, Duration position) {
    const headerSize = 44;
    if (bytes.length <= headerSize + 2) return 0.0;
    const bytesPerSecond = 24000 * 2; // 24kHz PCM16 mono
    final offset = headerSize +
        ((position.inMilliseconds * bytesPerSecond) ~/ 1000) & ~1;
    if (offset >= bytes.length - 2) return 0.0;
    final end = math.min(bytes.length - 1, offset + 960);
    var sumSq = 0.0;
    var count = 0;
    final data = ByteData.sublistView(bytes);
    for (var i = offset; i < end; i += 2) {
      final sample = data.getInt16(i, Endian.little) / 32768.0;
      sumSq += sample * sample;
      count++;
    }
    if (count == 0) return 0.0;
    final rms = math.sqrt(sumSq / count);
    return (rms * 3.5).clamp(0.0, 1.0);
  }

  Future<void> _preparePlaybackSession() async {
    final session = _audioSession ??= await AudioSession.instance;
    if (!_audioSessionConfigured) {
      await session.configure(const AudioSessionConfiguration.speech());
      _audioSessionConfigured = true;
    }
    if (!await session.setActive(true)) {
      throw StateError('Could not activate the audio playback session.');
    }
  }

  Uint8List wavFromPcm16Mono(Uint8List pcm, {int sampleRate = 24000}) {
    if (pcm.length.isOdd) {
      throw ArgumentError.value(
        pcm.length,
        'pcm.length',
        'Must contain whole PCM frames',
      );
    }
    final wav = Uint8List(44 + pcm.length);
    final header = ByteData.sublistView(wav);
    void writeAscii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        header.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    header.setUint32(4, 36 + pcm.length, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    header.setUint32(40, pcm.length, Endian.little);
    wav.setRange(44, wav.length, pcm);
    return wav;
  }

  Future<void> stopPlayback() async {
    _playbackGeneration++;
    if (_player != null) {
      await _audioPlayer.stop();
    }
  }

  void dispose() {
    _micSub?.cancel();
    _recorder?.dispose();
    _player?.dispose();
  }
}

class BytesWavAudioSource extends StreamAudioSource {
  BytesWavAudioSource(this._bytes);
  final Uint8List _bytes;

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    return StreamAudioResponse(
      rangeRequestsSupported: false,
      sourceLength: _bytes.length,
      contentLength: _bytes.length,
      offset: null,
      stream: Stream.value(_bytes),
      contentType: 'audio/wav',
    );
  }
}
