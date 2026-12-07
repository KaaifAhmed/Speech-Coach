import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists and retrieves the learner's JWT token securely.
class AuthStorage {
  AuthStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _jwtKey = 'speech_coach_jwt';
  final FlutterSecureStorage _storage;

  Future<String?> getToken() => _storage.read(key: _jwtKey);

  Future<void> saveToken(String token) =>
      _storage.write(key: _jwtKey, value: token);

  Future<void> clearToken() => _storage.delete(key: _jwtKey);
}
