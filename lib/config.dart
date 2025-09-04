import 'dart:io';

// You can still override with --dart-define=BASE_URL=...
String kBaseUrl = const String.fromEnvironment('BASE_URL',
    defaultValue: '') // if not passed, fill by platform
  .trim();

String get apiBaseUrl {
  if (kBaseUrl.isNotEmpty) return kBaseUrl;

  // sensible dev defaults:
  if (Platform.isAndroid) return 'http://172.20.10.3:8000';  //192.168.1.64   //172.20.10.3
  if (Platform.isIOS) return 'http://127.0.0.1:8000';
  return 'http://172.20.10.3:8000';
}
