import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';

import '../services/api_client.dart';
import '../services/auth_storage.dart';

class RnpNotificationPoller {
  static Timer? _timer;
  static final _ln = FlutterLocalNotificationsPlugin();
  static bool _inited = false;

  // Navigation
  static GlobalKey<NavigatorState>? _navKey;
  static void attachNavigator(GlobalKey<NavigatorState> key) {
    _navKey = key;
  }

  static const String _reportedRoute = '/rnp/reported';

  // Channel (no sound)
  static const String _channelId = 'rnp_report_alerts';
  static const String _channelName = 'Reported Vehicles Alerts';
  static const String _channelDesc = 'Alerts for newly reported vehicles.';
  static const String _actionClose = 'close_rnp_alert_action';

  // Alert cadence
  static const int _vibrateMs = 5000;              // vibrate duration
  static const Duration _repeatEvery = Duration(seconds: 7); // repeat period

  // Repeat logic state
  static int? _activeClaimId;
  static DateTime? _lastAlertStart;
  static bool _alertInProgress = false;

  static Future<void> _ensureInit() async {
    if (_inited) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _ln.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (resp) async {
        if (resp.actionId == _actionClose) {
          int? claimId;
          try {
            if (resp.payload != null && resp.payload!.isNotEmpty) {
              final m = jsonDecode(resp.payload!) as Map<String, dynamic>;
              claimId = int.tryParse('${m['claimId']}');
            }
          } catch (_) {}
          await _closeAlert(claimId);
          return;
        }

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

      await android?.createNotificationChannel(const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.high,
        playSound: false, // no sound
      ));

      await android?.requestPermission();
    }

    _inited = true;
  }

  /// Start polling every 1 second.
  static Future<void> start() async {
    await _ensureInit();
    stop();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
    _activeClaimId = null;
    _lastAlertStart = null;
    _alertInProgress = false;
  }

  static Future<void> _tick() async {
    try {
      final token = await AuthStorage.getToken();
      final profile = await AuthStorage.getProfile();
      if (token == null || profile == null) return;

      final access = (profile['access_level'] ?? '').toString().toLowerCase();
      if (access != 'rnp') return;

      final int userId = (profile['id'] is int)
          ? profile['id'] as int
          : int.tryParse('${profile['id']}') ?? 0;
      if (userId <= 0) return;

      final res = await ApiClient.I.dio.get(
        '/claim/get/rnp/notification/$userId',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      // If no JSON object body: no alert -> reset state
      if (res.data is! Map) {
        _activeClaimId = null;
        _lastAlertStart = null;
        _alertInProgress = false;
        return;
      }

      final m = res.data as Map;
      final claimId = m['id'] is int ? m['id'] as int : int.tryParse('${m['id']}');
      if (claimId == null) {
        _activeClaimId = null;
        _lastAlertStart = null;
        _alertInProgress = false;
        return;
      }

      // New claim or no active -> start immediately
      final now = DateTime.now();
      if (_activeClaimId != claimId) {
        _activeClaimId = claimId;
        _lastAlertStart = now;
        await _vibrateAndNotify(claimId);
        return;
      }

      // Same active claim:
      // if enough time passed and not already vibrating, re-alert
      if (!_alertInProgress &&
          (_lastAlertStart == null ||
              now.difference(_lastAlertStart!) >= _repeatEvery)) {
        _lastAlertStart = now;
        await _vibrateAndNotify(claimId);
      }
    } on DioException {
      // ignore transient errors
    } catch (_) {}
  }

  static Future<void> _vibrateAndNotify(int claimId) async {
    _alertInProgress = true;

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

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: false,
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
      iOS: DarwinNotificationDetails(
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

    // End this alert cycle after vibration window
    Future.delayed(const Duration(milliseconds: _vibrateMs), () async {
      await _ln.cancel(id);
      _alertInProgress = false;
    });
  }

  static Future<void> _closeAlert(int? claimId) async {
    try {
      try {
        await Vibration.cancel();
      } catch (_) {}

      if (claimId != null) {
        final token = await AuthStorage.getToken();
        final opts = token == null
            ? null
            : Options(headers: {'Authorization': 'Bearer $token'});
        await ApiClient.I.dio.get('/claim/close/notification/$claimId',
            options: opts);
      }
    } catch (_) {
      // ignore
    } finally {
      // stop repeating for this claim
      _activeClaimId = null;
      _lastAlertStart = null;
      _alertInProgress = false;

      _navKey?.currentState
          ?.pushNamedAndRemoveUntil(_reportedRoute, (r) => false);
    }
  }
}
