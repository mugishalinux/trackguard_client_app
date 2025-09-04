import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AuthStorage {
  static const _kTokenKey   = 'token';
  static const _kProfileKey = 'profile'; // JSON: {id,status,names,access_level}

  /// Save token + lightweight profile
  static Future<void> setSession({
    required String token,
    required int id,
    required int status,
    required String names,
    required String accessLevel,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTokenKey, token);
    final profile = {
      'id': id,
      'status': status,
      'names': names,
      'access_level': accessLevel,
    };
    await prefs.setString(_kProfileKey, jsonEncode(profile));
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kTokenKey);
  }

  static Future<Map<String, dynamic>?> getProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kProfileKey);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kTokenKey);
    await prefs.remove(_kProfileKey);
  }
}
