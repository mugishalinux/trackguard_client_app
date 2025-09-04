import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart' as gc;
import 'package:geolocator/geolocator.dart';
import '../models/vehicle.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';
import 'home_page.dart';

class SetParkingPage extends StatefulWidget {
  static const routeName = '/parking/set';
  const SetParkingPage({super.key});

  @override
  State<SetParkingPage> createState() => _SetParkingPageState();
}

class _SetParkingPageState extends State<SetParkingPage> {
  static const kPrimary = Color(0xFF3A7AFE);

  String _names = 'there!';
  List<Vehicle> _vehicles = [];
  Vehicle? _selected;
  bool _loading = false;

  double? _lat;
  double? _lng;
  String _address = '';

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future.wait([
      _loadProfileAndVehicles(),
      _getLocation(),
    ]);
  }

  Future<void> _loadProfileAndVehicles() async {
    final p = await AuthStorage.getProfile();
    final id = (p?['id'] is int)
        ? (p!['id'] as int)
        : int.tryParse('${p?['id']}') ?? 0;

    setState(() {
      _names = (p?['names'] as String?)?.trim().isNotEmpty == true
          ? p!['names'] as String
          : 'there!';
    });

    try {
      final res = await ApiClient.I.dio.get('/vehicle/per/user/$id');
      final list = (res.data as List)
          .map((e) => Vehicle.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _vehicles = list;
        if (list.length == 1) _selected = list.first;
      });
    } on DioException catch (e) {
      final String? msg =
          (e.response?.data is Map && e.response?.data['message'] != null)
              ? e.response?.data['message'].toString()
              : (e.message ?? 'Failed to load vehicles');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg!)));
      }
    }
  }

  Future<void> _getLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enable location services.')),
          );
        }
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever ||
          perm == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied.')),
          );
        }
        return;
      }

      // Get a fresh, high-accuracy fix
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.bestForNavigation,
        timeLimit: const Duration(seconds: 15),
      );

      // 1) Always show raw coordinates first (trusted)
      String addr =
          '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';

      // 2) Try reverse-geocoding; only accept if it looks like Rwanda
      try {
        final placemarks = await gc.placemarkFromCoordinates(
          pos.latitude,
          pos.longitude,
          localeIdentifier: 'en_RW', // hint language/region
        );

        if (placemarks.isNotEmpty) {
          final p = placemarks.first;

          // Accept only if the result is clearly in Rwanda (tweak as you like)
          final isRwanda = (p.country ?? '').toLowerCase().contains('rwanda');

          if (isRwanda) {
            final parts = <String>[
              if ((p.street ?? '').trim().isNotEmpty) p.street!.trim(),
              if ((p.subLocality ?? '').trim().isNotEmpty)
                p.subLocality!.trim(),
              if ((p.locality ?? '').trim().isNotEmpty) p.locality!.trim(),
              if ((p.administrativeArea ?? '').trim().isNotEmpty)
                p.administrativeArea!.trim(),
              if ((p.country ?? '').trim().isNotEmpty) p.country!.trim(),
            ];
            if (parts.isNotEmpty) {
              addr = parts.join(', ');
            }
          }
        }
      } catch (_) {
        // Keep the "lat, lng" fallback
      }

      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _address = addr; // either human address in Rwanda or the raw "lat, lng"
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Location error: $e')));
      }
    }
  }

  Future<void> _save() async {
    if (_selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a vehicle.')));
      return;
    }
    if (_lat == null || _lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location not available yet.')));
      return;
    }

    setState(() => _loading = true);
    try {
      // 👉 send numbers, not strings
      final payload = {
        "latitude": _lat, // double
        "longitude": _lng, // double
        "vehicleId": _selected!.id, // int
      };

      // NOTE: If your backend route is '/vehicle/location/location',
      // swap the URL below accordingly.
      await ApiClient.I.dio.put('/vehicle/location/parking', data: payload);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Parking position saved')),
      );

      Navigator.pushNamedAndRemoveUntil(
        context,
        HomePage.routeName,
        (_) => false,
      );
    } on DioException catch (e) {
      final String? msg =
          (e.response?.data is Map && e.response?.data['message'] != null)
              ? e.response?.data['message'].toString()
              : (e.message ?? 'Failed to save position');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg!)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Back'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.notifications_none, color: Colors.black87),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hi, $_names', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Set initial\nparking position',
              style: theme.textTheme.displaySmall?.copyWith(
                color: kPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),

            Center(
              child: Image.asset(
                'assets/images/parking.png',
                width: 220,
                height: 220,
                fit: BoxFit.contain,
              ),
            ),

            const SizedBox(height: 16),

            if (_vehicles.isNotEmpty) ...[
              Text('Vehicle', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F4F7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButton<Vehicle>(
                  value: _selected,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  hint: const Text('Select vehicle'),
                  items: _vehicles
                      .map((v) => DropdownMenuItem(
                            value: v,
                            child: Text('${v.model} — ${v.plateNumber}'),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _selected = v),
                ),
              ),
              const SizedBox(height: 16),
            ],

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF7ED48E)),
                color: const Color(0xFFEFFAF0),
              ),
              child: const Text('My Location',
                  style: TextStyle(fontSize: 12, color: Colors.black54)),
            ),
            const SizedBox(height: 8),

            // Address / coordinates (read-only)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F4F7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: TextField(
                controller: TextEditingController(text: _address),
                readOnly: true,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  icon: Icon(Icons.location_on_outlined),
                ),
              ),
            ),

            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _getLocation,
                icon: const Icon(Icons.my_location),
                label: const Text('Use my location'),
              ),
            ),

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _save,
                style: ButtonStyle(
                  backgroundColor: MaterialStateProperty.all(kPrimary),
                  foregroundColor: MaterialStateProperty.all(Colors.white),
                  padding: MaterialStateProperty.all(
                    const EdgeInsets.symmetric(vertical: 14),
                  ),
                  shape: MaterialStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
