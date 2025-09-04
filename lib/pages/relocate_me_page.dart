import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/api_client.dart';
import '../services/auth_storage.dart';

class RelocateMePage extends StatefulWidget {
  static const routeName = '/rnp/relocate';
  const RelocateMePage({Key? key}) : super(key: key);

  @override
  State<RelocateMePage> createState() => _RelocateMePageState();
}

class _RelocateMePageState extends State<RelocateMePage> {
  static const kPrimary = Color(0xFF3A7AFE);

  double? _lat;
  double? _lng;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _getLocation();
  }

  Future<bool> _ensurePermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      _snack('Please enable Location Services (GPS).');
      return false;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      _snack('Location permission denied.');
      return false;
    }
    return true;
  }

  Future<void> _getLocation() async {
    if (!await _ensurePermission()) return;
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    } catch (e) {
      _snack('Location error: $e');
    }
  }

  Future<void> _relocate() async {
    if (_lat == null || _lng == null) {
      _snack('Location not ready yet.');
      return;
    }

    setState(() => _loading = true);
    try {
      final p = await AuthStorage.getProfile();
      final token = await AuthStorage.getToken();
      final int userId = (p?['id'] is int) ? p!['id'] as int : int.tryParse('${p?['id']}') ?? 0;
      if (userId <= 0) {
        throw Exception('Invalid user id');
      }

      final payload = {
        "userId": userId,
        "latitude": _lat,
        "longitude": _lng,
      };

      await ApiClient.I.dio.put(
        '/user/relocation',
        data: payload,
        // If your ApiClient already attaches Authorization, you can drop this:
        options: token != null ? Options(headers: {'Authorization': 'Bearer $token'}) : null,
      );

      _snack('Location submitted.');
      if (mounted) Navigator.pop(context);
    } on DioException catch (e) {
      final msg = (e.response?.data is Map && e.response?.data['message'] != null)
          ? e.response?.data['message'].toString()
          : (e.message ?? 'Submit failed');
      _snack(msg!);
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Relocate Me')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Register my coordinates', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.my_location_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (_lat == null || _lng == null)
                        ? 'Fetching current location…'
                        : 'Lat: ${_lat!.toStringAsFixed(6)}  |  Lng: ${_lng!.toStringAsFixed(6)}',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                IconButton(
                  onPressed: _getLocation,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                ),
              ],
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _relocate,
                style: ButtonStyle(
                  backgroundColor: MaterialStateProperty.all(kPrimary),
                  foregroundColor: MaterialStateProperty.all(Colors.white),
                  padding: MaterialStateProperty.all(const EdgeInsets.symmetric(vertical: 14)),
                  shape: MaterialStateProperty.all(
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        height: 18, width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Relocate me'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
