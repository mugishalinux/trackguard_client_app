import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';

class AddVehiclePage extends StatefulWidget {
  static const routeName = '/vehicles/add';
  const AddVehiclePage({super.key});

  @override
  State<AddVehiclePage> createState() => _AddVehiclePageState();
}

class _AddVehiclePageState extends State<AddVehiclePage> {
  static const kPrimary = Color(0xFF3A7AFE);

  final _make = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _plate = TextEditingController();
  final _image = TextEditingController(); // <— user enters URL/path string

  bool _agree = true;
  bool _loading = false;

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFFF2F4F7),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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

  Future<void> _submit() async {
    if (!_agree) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please agree to the policy')),
      );
      return;
    }
    if (_model.text.trim().isEmpty ||
        _plate.text.trim().isEmpty ||
        _year.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final profile = await AuthStorage.getProfile();
      final int userId = (profile?['id'] is int)
          ? profile!['id'] as int
          : int.tryParse('${profile?['id']}') ?? 0;

      // Combine make + model to fit your API which expects one "model" string
      final combinedModel = (_make.text.trim().isEmpty)
          ? _model.text.trim()
          : '${_make.text.trim()} ${_model.text.trim()}';

      final payload = {
        "model": combinedModel,
        "plateNumber": _plate.text.trim(),
        "year": int.tryParse(_year.text.trim()) ?? 0,
        "imagePath": _image.text.trim(), // <— send user-entered string
        "userId": userId,
      };

      await ApiClient.I.dio.post('/vehicle/createVehicle', data: payload);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vehicle registered')),
      );
      Navigator.pop(context, true); // return created=true
    } on DioException catch (e) {
      final msg = e.response?.data is Map && e.response?.data['message'] != null
          ? e.response?.data['message'].toString()
          : (e.message ?? 'Registration failed');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg!)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const spacing = SizedBox(height: 14);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Register Vehicle'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            spacing,
            Text('Make', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextField(controller: _make, decoration: _dec('Honda')),
            spacing,
            Text('Model', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextField(controller: _model, decoration: _dec('A5')),
            spacing,
            Text('Vehicle Year', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextField(
              controller: _year,
              keyboardType: TextInputType.number,
              decoration: _dec('2012'),
            ),
            spacing,
            Text('Plate number', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextField(controller: _plate, decoration: _dec('RAB 456 Z')),
            spacing,
            Text('Image path (URL)',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextField(
                controller: _image,
                decoration: _dec('https://example.com/car.jpg')),
            const SizedBox(height: 12),
            Row(
              children: [
                Checkbox(
                  value: _agree,
                  onChanged: (v) => setState(() => _agree = v ?? false),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4)),
                ),
                const Expanded(
                    child: Text('Agree the terms of use and privacy policy')),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ButtonStyle(
                  backgroundColor: MaterialStateProperty.all(kPrimary),
                  foregroundColor: MaterialStateProperty.all(Colors.white),
                  padding: MaterialStateProperty.all(
                    const EdgeInsets.symmetric(vertical: 14),
                  ),
                  shape: MaterialStateProperty.all(
                    RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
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
                    : const Text('Register'),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
