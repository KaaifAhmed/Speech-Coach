/// API configuration for SpeechCoach backend.
class ApiConfig {
  ApiConfig._();

  /// Base HTTP URL for REST endpoints. Override via `--dart-define=API_BASE_URL=...`.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:9000',
  );

  static const bool useNgrokSkipBrowserWarning = bool.fromEnvironment(
    'NGROK_SKIP_BROWSER_WARNING',
    defaultValue: true,
  );

  /// Base WebSocket URL for live conversation sessions.
  static String get wsBaseUrl {
    if (baseUrl.startsWith('https://')) {
      return baseUrl.replaceFirst('https://', 'wss://');
    }
    return baseUrl.replaceFirst('http://', 'ws://');
  }

  static Uri wsSessionUri(String sessionId) =>
      Uri.parse('$wsBaseUrl/ws/sessions/$sessionId');
}
