// lib/services/rnp_alert_poller.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';

import '../services/api_client.dart';
import '../services/auth_storage.dart';

class RnpAlertPoller {
  static Timer? _timer;
  static final _ln = FlutterLocalNotificationsPlugin();
  static bool _inited = false;

  // navigator so we can route after closing the alert
  static GlobalKey<NavigatorState>? _navKey;
  static void attachNavigator(GlobalKey<NavigatorState> key) {
    _navKey = key;
  }

  // Routes (must match your routes table)
  static const String _reportedRoute = '/rnp/reported';

  // Notification channel & action
  static const String _channelId = 'rnp_report_alerts';
  static const String _channelName = 'Reported Vehicles Alerts';
  static const String _channelDesc = 'Alerts for newly reported vehicles.';
  static const String _actionClose = 'close_rnp_alert_action';

  // Vibrate duration (ms)
  static const int _vibrateMs = 7000;

  // Avoid spamming the same claim
  static int? _lastClaimIdShown;

  static Future<void> _ensureInit() async {
    if (_inited) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const init = InitializationSettings(android: androidInit);

    await _ln.initialize(
      init,
      onDidReceiveNotificationResponse: (NotificationResponse resp) async {
        if (resp.actionId == _actionClose) {
          // payload carries the claimId
          int? claimId;
          try {
            final p = resp.payload;
            if (p != null && p.isNotEmpty) {
              final map = jsonDecode(p) as Map<String, dynamic>;
              claimId = int.tryParse(map['claimId'].toString());
            }
          } catch (_) {}
          await _onCloseAlertAction(claimId);
          return;
        }

        // Tapped notification body -> show reported list
        if (resp.notificationResponseType ==
            NotificationResponseType.selectedNotification) {
          _navKey?.currentState
              ?.pushNamedAndRemoveUntil(_reportedRoute, (r) => false);
        }
      },
    );

    if (Platform.isAndroid) {
      final android = _ln.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      final channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.high,
        playSound: false, // NO sound
      );
      await android?.createNotificationChannel(channel);

      // Android 13+ runtime permission
      await android?.requestPermission();
    }

    _inited = true;
  }

  /// Start polling every 1s (RNP only).
  static Future<void> start() async {
    await _ensureInit();
    stop();
    _tick(); // run immediately
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
  }

  static Future<void> _tick() async {
    try {
      final token = await AuthStorage.getToken();
      final profile = await AuthStorage.getProfile();
      if (profile == null) return;

      final access = (profile['access_level'] ?? '').toString().toLowerCase();
      if (access != 'rnp') return; // only for RNP officers

      final int userId = (profile['id'] is int)
          ? profile['id'] as int
          : int.tryParse('${profile['id']}') ?? 0;
      if (userId <= 0) return;

      final options = token == null
          ? null
          : Options(headers: {'Authorization': 'Bearer $token'});

      final res = await ApiClient.I.dio.get(
        '/claim/get/rnp/notification/$userId',
        options: options,
      );

      // When there's no claim, server returns 200 with empty body.
      if (res.data == null ||
          (res.data is String && (res.data as String).isEmpty)) {
        return;
      }
      if (res.data is! Map) return;

      final claim = res.data as Map;
      final claimId = (claim['id'] is int)
          ? claim['id'] as int
          : int.tryParse('${claim['id']}');
      if (claimId == null) return;

      // Don't re-alert the same claim repeatedly
      if (_lastClaimIdShown == claimId) return;
      _lastClaimIdShown = claimId;

      await _vibrateAndNotify(claimId);
    } on DioException {
      // ignore network hiccups
    } catch (_) {/* keep timer alive */}
  }

  static Future<void> _vibrateAndNotify(int claimId) async {
    // Vibrate (no sound)
    try {
      final hasVib = await Vibration.hasVibrator() ?? false;
      if (hasVib) {
        final hasAmp = await Vibration.hasAmplitudeControl() ?? false;
        if (hasAmp) {
          await Vibration.vibrate(duration: _vibrateMs, amplitude: 255);
        } else {
          await Vibration.vibrate(duration: _vibrateMs);
        }
      }
    } catch (_) {}

    await _ensureInit();

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: false, // ensure silent
        enableVibration: true,
        onlyAlertOnce: true,
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(
            _actionClose,
            'Close alert',
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: false,
      ),
    );

    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await _ln.show(
      id,
      'Vehicle reported for search',
      'Tap to view or press Close.',
      details,
      payload: jsonEncode({'claimId': claimId}),
    );

    // auto-cancel after the vibration window (optional)
    Future.delayed(const Duration(milliseconds: _vibrateMs), () {
      _ln.cancel(id);
    });
  }

  static Future<void> _onCloseAlertAction(int? claimId) async {
    try {
      // Stop any remaining vibration
      try {
        await Vibration.cancel();
      } catch (_) {}

      if (claimId != null) {
        final token = await AuthStorage.getToken();
        final options = token == null
            ? null
            : Options(headers: {'Authorization': 'Bearer $token'});

        await ApiClient.I.dio.get(
          '/claim/close/notification/$claimId',
          options: options,
        );
      }
    } catch (_) {
      // ignore errors
    } finally {
      // Go to the reported vehicles list
      _navKey?.currentState
          ?.pushNamedAndRemoveUntil(_reportedRoute, (r) => false);
    }
  }
}
