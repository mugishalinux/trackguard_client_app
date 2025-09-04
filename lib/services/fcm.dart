// lib/services/fcm.dart
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:dio/dio.dart';
import 'api_client.dart';

class FcmService {
  /// Request permission (iOS) + register the FCM token in your backend.
  /// Safe to call after login (you already do it).
  static Future<void> syncTokenWithBackend() async {
    try {
      // iOS/macOS asks user; Android usually grants automatically (A13+ shows system dialog)
      await FirebaseMessaging.instance.requestPermission();

      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      await ApiClient.I.dio.post(
        '/push/register-token',
        data: {
          'token': token,
          'platform': Platform.isAndroid
              ? 'android'
              : (Platform.isIOS ? 'ios' : 'other'),
          'app': 'client',
        },
        // If your ApiClient doesn't auto-attach JWT, add headers here
        // options: Options(headers: {'Authorization': 'Bearer <jwt>'}),
      );

      // Keep backend in sync if FCM rotates the token
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        try {
          await ApiClient.I.dio.post(
            '/push/register-token',
            data: {
              'token': newToken,
              'platform': Platform.isAndroid
                  ? 'android'
                  : (Platform.isIOS ? 'ios' : 'other'),
              'app': 'client',
            },
          );
        } catch (_) {/* ignore */}
      });
    } catch (_) {
      // Don’t block login if this fails
    }
  }

  /// Optional: call this on logout to remove the current token from backend
  static Future<void> unregisterToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await ApiClient.I.dio.delete(
        '/push/unregister-token',
        data: {'token': token},
      );
    } catch (_) {/* ignore */}
  }
}
