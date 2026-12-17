import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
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
  ConcatenatingAudioSource? _livePlaylist;
  final BytesBuilder _livePrebuffer = BytesBuilder(copy: false);
  bool _liveStreamStarted = false;
  static const int _initialPrebufferBytes = 9600; // ~200ms @ 24kHz PCM16 mono

  AudioRecorder get _audioRecorder => _recorder ??= AudioRecorder();
  AudioPlayer get _audioPlayer => _player ??= AudioPlayer();

  Future<void> startRecording(void Function(Uint8List chunk) onChunk) async {
    var status = await Permission.microphone.status;
    if (!status.isGranted) {
      status = await Permission.microphone.request();
    }
    if (status.isPermanentlyDenied) {
      await openAppSettings();
      throw StateError(
        'Microphone permission is permanently denied. Please enable it in app settings.',
      );
    }
    if (!status.isGranted) {
      throw StateError(
        'Microphone permission not granted. Please allow microphone access to speak.',
      );
    }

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

  /// Appends a live PCM16 24kHz mono chunk, starting playback once prebuffered.
  Future<void> appendLivePcmChunk(
    Uint8List pcmChunk, {
    void Function()? onPlaybackStarted,
  }) async {
    if (pcmChunk.isEmpty) return;
    _livePrebuffer.add(pcmChunk);
    audioLevel.value = _samplePcmRms(pcmChunk);

    if (!_liveStreamStarted && _livePrebuffer.length >= _initialPrebufferBytes) {
      _liveStreamStarted = true;
      final initialWav = _wrapPcmAsWav(_livePrebuffer.takeBytes());
      final playlist = ConcatenatingAudioSource(
        children: [BytesWavAudioSource(initialWav)],
      );
      _livePlaylist = playlist;
      await _preparePlaybackSession();
      await _audioPlayer.setAudioSource(playlist);
      onPlaybackStarted?.call();
      unawaited(_audioPlayer.play());
    } else if (_liveStreamStarted && _livePlaylist != null) {
      final chunkWav = _wrapPcmAsWav(pcmChunk);
      _livePrebuffer.clear();
      await _livePlaylist!.add(BytesWavAudioSource(chunkWav));
    }
  }

  Future<void> finishLivePcmStream() async {
    if (_livePrebuffer.isNotEmpty) {
      final remainingWav = _wrapPcmAsWav(_livePrebuffer.takeBytes());
      if (!_liveStreamStarted) {
        _liveStreamStarted = true;
        await playBytes(remainingWav);
      } else if (_livePlaylist != null) {
        await _livePlaylist!.add(BytesWavAudioSource(remainingWav));
      }
    }
    _liveStreamStarted = false;
    _livePlaylist = null;
    audioLevel.value = 0.0;
  }

  void resetLivePcmStream() {
    _livePrebuffer.clear();
    _liveStreamStarted = false;
    _livePlaylist = null;
    audioLevel.value = 0.0;
  }

  double _samplePcmRms(Uint8List pcm) {
    if (pcm.length < 2) return 0.0;
    var sumSq = 0.0;
    var count = 0;
    final data = ByteData.sublistView(pcm);
    for (var i = 0; i < pcm.length - 1; i += 2) {
      final sample = data.getInt16(i, Endian.little) / 32768.0;
      sumSq += sample * sample;
      count++;
    }
    if (count == 0) return 0.0;
    return (math.sqrt(sumSq / count) * 3.5).clamp(0.0, 1.0);
  }

  Uint8List _wrapPcmAsWav(Uint8List pcm) {
    const sampleRate = 24000;
    const byteRate = sampleRate * 2;
    final header = ByteData(44);
    header.setUint32(0, 0x52494646, Endian.big);
    header.setUint32(4, 36 + pcm.length, Endian.little);
    header.setUint32(8, 0x57415645, Endian.big);
    header.setUint32(12, 0x666D7420, Endian.big);
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    header.setUint32(36, 0x64617461, Endian.big);
    header.setUint32(40, pcm.length, Endian.little);
    final out = Uint8List(44 + pcm.length);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, out.length, pcm);
    return out;
  }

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
