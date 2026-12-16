import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/api_config.dart';

/// WebSocket client for live conversation audio/control frames.
class WsClient {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  final _eventController = StreamController<Map<String, dynamic>>.broadcast();
  final _errorController = StreamController<Object>.broadcast();

  Stream<Map<String, dynamic>> get events => _eventController.stream;
  Stream<Object> get errors => _errorController.stream;
  bool get isConnected => _channel != null;

  Future<void> connect(String sessionId, {String? jwtToken}) async {
    await disconnect();
    final baseUri = ApiConfig.wsSessionUri(sessionId);
    final uri = (jwtToken != null && jwtToken.isNotEmpty)
        ? baseUri.replace(queryParameters: {'token': jwtToken})
        : baseUri;

    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    await channel.ready;

    _subscription = channel.stream.listen(
      (message) {
        if (message is String) {
          final decoded = jsonDecode(message);
          if (decoded is Map<String, dynamic>) {
            _eventController.add(decoded);
          }
        } else if (message is List<int>) {
          _eventController.add({
            'type': 'ai_audio',
            'bytes': Uint8List.fromList(message),
          });
        }
      },
      onError: (Object err) {
        _errorController.add(err);
      },
      onDone: () {
        _channel = null;
        _eventController.add({'type': 'ws_closed'});
      },
    );
  }

  void sendJson(Map<String, dynamic> payload) {
    _channel?.sink.add(jsonEncode(payload));
  }

  void sendAudioChunk(Uint8List bytes) {
    sendJson({'type': 'audio_chunk', 'data': base64Encode(bytes)});
  }

  void sendTurnEnd() {
    sendJson({'type': 'turn_end'});
  }

  void sendUserNudge() {
    sendJson({'type': 'nudge_user', 'text': 'nudge the user'});
  }

  void sendResyncContext(List<Map<String, String>> turnHistory) {
    sendJson({'type': 'resync_context', 'recentTurns': turnHistory});
  }

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }

  void dispose() {
    disconnect();
    _eventController.close();
    _errorController.close();
  }
}
