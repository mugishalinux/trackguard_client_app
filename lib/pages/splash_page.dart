import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../services/auth_storage.dart';
import '../services/api_client.dart';
import 'welcome.dart';
import 'home_page.dart';
import 'rnp_home_page.dart';

class SplashPage extends StatefulWidget {
  static const routeName = '/splash';
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future.delayed(const Duration(milliseconds: 500));

    final token = await AuthStorage.getToken();
    if (!mounted) return;

    if (token == null || token.isEmpty) {
      Navigator.pushReplacementNamed(context, WelcomePage.routeName);
      return;
    }

    // We have a token: try to fetch the *fresh* user from backend.
    final stored = await AuthStorage.getProfile();
    final int id = (stored?['id'] is int)
        ? stored!['id'] as int
        : int.tryParse('${stored?['id']}') ?? 0;

    String? access; // normalized

    if (id > 0) {
      try {
        final res = await ApiClient.I.dio.get(
          '/user/$id',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (res.data is Map) {
          final m = res.data as Map;
          access = (m['access_level'] ?? m['accessLevel'] ?? '')
              .toString()
              .trim()
              .toLowerCase();

          // Optional: refresh cached profile
          final names = '${(m['firstName'] ?? '').toString().trim()} ${(m['lastName'] ?? '').toString().trim()}'.trim();
          final status = (m['status'] is int) ? m['status'] as int : int.tryParse('${m['status']}') ?? 0;
          await AuthStorage.setSession(
            token: token,
            id: id,
            status: status,
            names: names.isEmpty ? (stored?['names'] ?? '').toString() : names,
            accessLevel: access ?? (stored?['access_level'] ?? stored?['accessLevel'] ?? '').toString(),
          );
        }
      } on DioException {
        // ignore and fall back to locally stored value
      } catch (_) {}
    }

    // Fallback to stored value if network failed / id missing
    access ??= ((stored?['access_level'] ?? stored?['accessLevel'] ?? '')
        .toString()
        .trim()
        .toLowerCase());

      

    Navigator.pushReplacementNamed(
      context,
      access == 'rnp' ? RnpHomePage.routeName : HomePage.routeName,
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
