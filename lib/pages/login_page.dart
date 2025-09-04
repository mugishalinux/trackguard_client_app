import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:trackguard_client_app/pages/rnp_home_page.dart';
import 'package:trackguard_client_app/services/fcm.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';
import 'home_page.dart';

class LoginPage extends StatefulWidget {
  static const routeName = '/login';
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _loading = false;

  // UI colors
  static const kPrimary = Color(0xFF3A7AFE);
  static const kHintGrey = Color(0xFF9AA0A6);
  static const kFillGrey = Color(0xFFF2F4F7);
  static const kForgot = Color(0xFFFF8A00);

  InputDecoration _decoration(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: kHintGrey),
      suffixIcon: suffix,
      filled: true,
      fillColor: kFillGrey,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: kPrimary, width: 1.4),
      ),
    );
  }

  Future<void> _login() async {
    final phone = _phone.text.trim();
    final pass  = _password.text;

    if (phone.isEmpty || pass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter phone and password')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final res = await ApiClient.I.dio.post(
        '/user/auth/login/user',
        data: {'phone': phone, 'password': pass},
      );

      final data = res.data;
      if (data is! Map) throw Exception('Unexpected response format');

      final token     = (data['jwtToken'] ?? '').toString();
      final id        = (data['id'] is int) ? data['id'] as int : int.tryParse('${data['id']}') ?? 0;
      final status    = (data['status'] is int) ? data['status'] as int : int.tryParse('${data['status']}') ?? 0;
      final names     = (data['names'] ?? '').toString();
      final accessRaw = (data['access_level'] ?? '').toString();
      final accessLvl = accessRaw.trim().toLowerCase(); // ← normalize

      if (token.isEmpty) throw Exception('Invalid server response (no jwtToken)');

      // Persist session (make sure storage uses the same key name consistently)
      await AuthStorage.setSession(
        token: token,
        id: id,
        status: status,
        names: names,
        accessLevel: accessLvl, // store normalized value
      );

      // Optional; safe if your backend ignores
      try { await FcmService.syncTokenWithBackend(); } catch (_) {}

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        accessLvl == 'rnp' ? RnpHomePage.routeName : HomePage.routeName,
        (_) => false,
      );
    } on DioException catch (e) {
      final msg = (e.response?.data is Map && e.response?.data['message'] != null)
          ? e.response!.data['message'].toString()
          : (e.message ?? 'Login failed');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(leading: const BackButton(), titleSpacing: 0, title: const Text('Back')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sign in',
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: kPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: (theme.textTheme.displaySmall?.fontSize ?? 36) + 4,
                      )),
                  const SizedBox(height: 10),
                  Text('Please log in into your account',
                      style: theme.textTheme.bodyMedium?.copyWith(color: Colors.black54, fontSize: 16)),
                  const SizedBox(height: 20),
                  Text('Phone', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: _decoration(
                      '07xxxxxxxx',
                      suffix: (_phone.text.trim().length >= 10)
                          ? const Icon(Icons.check, color: Colors.green)
                          : null,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  Text('Password', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _password,
                    obscureText: !_showPassword,
                    decoration: _decoration(
                      '********',
                      suffix: IconButton(
                        icon: Icon(_showPassword ? Icons.visibility : Icons.visibility_off,
                            color: Colors.grey.shade700),
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {},
                      child: const Text('Forgot password?', style: TextStyle(color: kForgot)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _login,
                      style: ButtonStyle(
                        backgroundColor: MaterialStateProperty.all(kPrimary),
                        foregroundColor: MaterialStateProperty.all(Colors.white),
                        padding: MaterialStateProperty.all(const EdgeInsets.symmetric(vertical: 14)),
                        shape: MaterialStateProperty.all(
                          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        textStyle: MaterialStateProperty.all(const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      child: _loading
                          ? const SizedBox(
                              height: 18, width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Sign in'),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
