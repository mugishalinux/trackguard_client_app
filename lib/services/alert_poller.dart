// lib/services/alert_poller.dart
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart'; // for GlobalKey<NavigatorState>
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';

import '../services/api_client.dart';
import '../services/auth_storage.dart';

class AlertPoller {
  static Timer? _timer;
  static final _ln = FlutterLocalNotificationsPlugin();
  static bool _inited = false;

  // Use a navigator key so we can route from notification actions.
  static GlobalKey<NavigatorState>? _navKey;
  static void attachNavigator(GlobalKey<NavigatorState> key) {
    _navKey = key;
  }

  // Routes
  static const String _homeRoute = '/home';

  // Channel + sound
  static const String _channelId = 'movement_alerts_siren';
  static const String _channelName = 'Movement Alerts (Siren)';
  static const String _channelDesc = 'Alerts when a parked vehicle moves.';
  static const String _rawSound = 'warning'; // res/raw/warning.mp3

  // Action IDs
  static const String _actionClose = 'close_alert_action';

  // 7 seconds (vibration + sound window)
  static const int _alertMs = 7000;

  static Future<void> _ensureInit() async {
    if (_inited) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _ln.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse resp) async {
        // Tapped on the action button?
        if (resp.actionId == _actionClose) {
          await _onCloseAlertAction();
          return;
        }

        // If user tapped the body of the notification (optional: go Home)
        if (resp.notificationResponseType ==
            NotificationResponseType.selectedNotification) {
          _navKey?.currentState
              ?.pushNamedAndRemoveUntil(_homeRoute, (r) => false);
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
        playSound: true,
        sound: RawResourceAndroidNotificationSound(_rawSound),
      );
      await android?.createNotificationChannel(channel);

      // Android 13+ runtime permission for notifications
      await android?.requestPermission();
    }

    _inited = true;
  }

  /// Start polling every 20 seconds.
  static Future<void> start() async {
    await _ensureInit();
    stop(); // avoid multiple timers
    _tick(); // run immediately once
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _tick());
  }

  /// Stop polling.
  static void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// One polling cycle.
  static Future<void> _tick() async {
    try {
      final token = await AuthStorage.getToken();
      final profile = await AuthStorage.getProfile();
      if (token == null || profile == null) return;

      final access = (profile['access_level'] ?? '').toString().toLowerCase();
      if (access != 'client') return;

      final int userId = (profile['id'] is int)
          ? profile['id'] as int
          : int.tryParse('${profile['id']}') ?? 0;
      if (userId <= 0) return;

      final res = await ApiClient.I.dio.get(
        '/user/$userId',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (res.data is! Map) return;
      final data = res.data as Map;
      final moved = data['isCarMoved'] == true;

      if (moved) {
        await _alertAndVibrate();
      }
    } on DioException {
      // ignore & retry next tick
    } catch (_) {}
  }

  static Future<void> _alertAndVibrate() async {
    // Vibrate ~7s (best effort; some devices cap long durations)
    try {
      final hasVib = await Vibration.hasVibrator() ?? false;
      if (hasVib) {
        final hasAmp = await Vibration.hasAmplitudeControl() ?? false;

        // Try a single long vibration; if a device caps it, you can switch to a pattern.
        if (hasAmp) {
          await Vibration.vibrate(duration: _alertMs, amplitude: 255);
        } else {
          await Vibration.vibrate(duration: _alertMs);
        }
      }
    } catch (_) {}

    await _ensureInit();

    // Android notification with an action button
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(_rawSound),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        onlyAlertOnce: true,
        enableVibration: true,
        timeoutAfter: _alertMs, // auto-cancel after 7s
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(
            _actionClose,
            'Close alert',
            showsUserInterface: true,
            cancelNotification: true, // dismiss on tap
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    );

    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await _ln.show(
      id,
      'Vehicle movement detected',
      'Your vehicle moved from the parked location.',
      details,
    );

    // Explicitly cancel after 7s to ensure sound stops on all vendors
    Future.delayed(const Duration(milliseconds: _alertMs), () {
      _ln.cancel(id);
    });
  }

  /// Handles tap on the "Close alert" action button:
  /// - calls PUT /user/close/alert/{userId}
  /// - stops any vibration
  /// - navigates to Home
  static Future<void> _onCloseAlertAction() async {
    try {
      // Stop vibration if still running
      try {
        await Vibration.cancel();
      } catch (_) {}

      final token = await AuthStorage.getToken();
      final profile = await AuthStorage.getProfile();
      if (token == null || profile == null) return;

      final int userId = (profile['id'] is int)
          ? profile['id'] as int
          : int.tryParse('${profile['id']}') ?? 0;
      if (userId <= 0) return;

      await ApiClient.I.dio.put(
        '/user/close/alert/$userId',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } catch (_) {
      // ignore errors; still navigate
    } finally {
      // Go Home
      _navKey?.currentState?.pushNamedAndRemoveUntil(_homeRoute, (r) => false);
    }
  }
}
