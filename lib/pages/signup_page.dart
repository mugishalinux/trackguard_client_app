import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'login_page.dart';

class SignUpPage extends StatefulWidget {
  static const routeName = '/signup';
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  // single Names field (we'll split to first/last on submit)
  final _names = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();

  bool _agree = true;
  bool _showPass = false;
  bool _showConfirm = false;
  bool _loading = false;

  // theme colors to match your mock
  static const kPrimary = Color(0xFF3A7AFE);
  static const kFillGrey = Color(0xFFF2F4F7);
  static const kHintGrey = Color(0xFF9AA0A6);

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

  Future<void> _submit() async {
    if (!_agree) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please agree to the policy')),
      );
      return;
    }
    if (_pass.text != _confirm.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }
    if (_names.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _email.text.trim().isEmpty ||
        _pass.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    // split Names into first/last
    final parts = _names.text.trim().split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    setState(() => _loading = true);
    try {
      final payload = {
        "firstName": firstName,
        "lastName": lastName,
        "phoneNumber": _phone.text.trim(),
        "email": _email.text.trim(),
        "password": _pass.text,
        // hidden fields as requested
        "access_level": "client",
        "role": "CLIENT",
      };

      await ApiClient.I.dio.post('/user/createUser', data: payload);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account created. Please sign in.')),
      );
      Navigator.pushNamedAndRemoveUntil(
        context,
        LoginPage.routeName,
        (_) => false,
      );
    } on DioException catch (e) {
      final String? msg =
          (e.response?.data is Map && e.response?.data['message'] != null)
              ? e.response?.data['message'].toString()
              : (e.message ?? 'Sign up failed');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg!)));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = const SizedBox(height: 14);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        titleSpacing: 0,
        title: const Text('Back'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title
              Text(
                'Sign up',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: kPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize:
                      (theme.textTheme.displaySmall?.fontSize ?? 36) + 4,
                ),
              ),
              spacing,

              // Names
              Text('Names', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              TextField(
                controller: _names,
                decoration: _decoration('Your full name'),
              ),

              spacing,

              // Phone
              Text('Phone number', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: _decoration('07xxxxxxxx'),
              ),

              spacing,

              // Email
              Text('Email', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: _decoration('myemail@gmail.com'),
              ),

              spacing,

              // Password
              Text('Password', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              TextField(
                controller: _pass,
                obscureText: !_showPass,
                decoration: _decoration('********').copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _showPass ? Icons.visibility : Icons.visibility_off,
                      color: Colors.grey.shade700,
                    ),
                    onPressed: () => setState(() => _showPass = !_showPass),
                  ),
                ),
              ),

              spacing,

              // Confirm
              Text('Renter again', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              TextField(
                controller: _confirm,
                obscureText: !_showConfirm,
                decoration: _decoration('********').copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _showConfirm ? Icons.visibility : Icons.visibility_off,
                      color: Colors.grey.shade700,
                    ),
                    onPressed: () =>
                        setState(() => _showConfirm = !_showConfirm),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Checkbox
              Row(
                children: [
                  Checkbox(
                    value: _agree,
                    onChanged: (v) => setState(() => _agree = v ?? false),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const Expanded(
                    child: Text('Agree the terms of use and privacy policy'),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              // Submit button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  style: ButtonStyle(
                    backgroundColor:
                        MaterialStateProperty.all(kPrimary),
                    foregroundColor:
                        MaterialStateProperty.all(Colors.white),
                    padding: MaterialStateProperty.all(
                      const EdgeInsets.symmetric(vertical: 14),
                    ),
                    shape: MaterialStateProperty.all(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    textStyle: MaterialStateProperty.all(
                      const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  child: _loading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Sign up'),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
