import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static const _storage = FlutterSecureStorage();

  static const _keyEmail = "saved_email";
  static const _keyPassword = "saved_password";

  // Save credentials
  static Future<void> saveCredentials(String email, String password) async {
    await _storage.write(key: _keyEmail, value: email);
    await _storage.write(key: _keyPassword, value: password);
  }

  // Get saved email
  static Future<String?> getEmail() async {
    return await _storage.read(key: _keyEmail);
  }

  // Get saved password
  static Future<String?> getPassword() async {
    return await _storage.read(key: _keyPassword);
  }

  // Clear credentials (optional for logout)
  static Future<void> clear() async {
    await _storage.delete(key: _keyEmail);
    await _storage.delete(key: _keyPassword);
  }
}
