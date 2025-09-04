import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/vehicle.dart';
import '../services/api_client.dart';

class VehicleTrackPage extends StatefulWidget {
  static const routeName = '/track/vehicle';

  final Vehicle vehicle;
  const VehicleTrackPage({super.key, required this.vehicle});

  @override
  State<VehicleTrackPage> createState() => _VehicleTrackPageState();
}

class _VehicleTrackPageState extends State<VehicleTrackPage> {
  static const kPrimary = Color(0xFF3A7AFE);

  GoogleMapController? _mapCtrl;
  Marker? _carMarker;
  Timer? _ticker;
  String _address = 'Kigali, Rwanda';

  /// Start somewhere near downtown Kigali.
  LatLng _pos = const LatLng(-1.94995, 30.05885);

  // A tiny route to simulate movement (Kigali center-ish).
  final List<LatLng> _route = const [
    LatLng(-1.94995, 30.05885),
    LatLng(-1.95130, 30.06220),
    LatLng(-1.95270, 30.06490),
    LatLng(-1.95390, 30.06740),
    LatLng(-1.95510, 30.07020),
    LatLng(-1.95310, 30.07280),
    LatLng(-1.95160, 30.06980),
    LatLng(-1.95030, 30.06490),
  ];
  int _idx = 0;

  @override
  void initState() {
    super.initState();
    _initMarker();
    _startTracking();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _initMarker() {
    _carMarker = Marker(
      markerId: const MarkerId('car'),
      position: _pos,
      infoWindow: InfoWindow(
        title: widget.vehicle.model,
        snippet: widget.vehicle.plateNumber,
      ),
    );
  }

  /// If you add a real endpoint (e.g., `/vehicle/location/{id}` -> {lat,lng,address}),
  /// this will try to use it; if it fails, we fall back to simulation.
  void _startTracking() {
    // Try server every 5s; if it throws, we simulate instead.
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        // --- OPTIONAL REAL POLL (uncomment & implement on backend)
        // final res = await ApiClient.I.dio.get('/vehicle/location/${widget.vehicle.id}');
        // final data = res.data as Map<String, dynamic>;
        // final lat = (data['lat'] as num).toDouble();
        // final lng = (data['lng'] as num).toDouble();
        // final addr = (data['address'] ?? 'Kigali, Rwanda').toString();
        // _updatePosition(LatLng(lat, lng), addr);
        // return;

        // --- SIMULATION (fallback) ---
        _idx = (_idx + 1) % _route.length;
        final next = _route[_idx];
        _updatePosition(next, 'Kigali, Rwanda');
      } catch (_) {
        // If polling fails, continue simulating:
        _idx = (_idx + 1) % _route.length;
        final next = _route[_idx];
        _updatePosition(next, 'Kigali, Rwanda');
      }
    });
  }

  Future<void> _updatePosition(LatLng p, String addr) async {
    _pos = p;
    _address = addr;
    _carMarker = _carMarker?.copyWith(positionParam: p);

    if (mounted) {
      setState(() {});
      await _mapCtrl?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: p, zoom: 15.5, tilt: 0, bearing: 0),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Track Vehicle'),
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
            // Map
            SizedBox(
              height: 260,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(target: _pos, zoom: 14.5),
                  onMapCreated: (c) => _mapCtrl = c,
                  myLocationButtonEnabled: false,
                  myLocationEnabled: false,
                  zoomControlsEnabled: false,
                  markers: {
                    if (_carMarker != null) _carMarker!,
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Address row (styled like the mock)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Vehicle Location',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 12,
                    )),
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.red.shade200),
                    borderRadius: BorderRadius.circular(6),
                    color: Colors.white,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_on, color: Colors.red.shade400),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _address,
                          style: const TextStyle(color: Colors.black87),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Blue info card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              decoration: const BoxDecoration(
                color: kPrimary,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(36),
                  topRight: Radius.circular(36),
                  bottomLeft: Radius.circular(36),
                  bottomRight: Radius.circular(36),
                ),
              ),
              child: DefaultTextStyle(
                style: const TextStyle(color: Colors.white, height: 1.6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Car information',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _kv('Modal :', _firstWord(v.model)), // label copied from mock
                    _kv('Year  :', v.year > 0 ? '${v.year}' : '-'),
                    _kv('Plate N', v.plateNumber),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Text(
                k,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                v,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ),
          ],
        ),
      );

  String _firstWord(String s) {
    final t = s.trim();
    if (t.isEmpty) return '-';
    final parts = t.split(RegExp(r'\s+'));
    return parts.first;
  }
}
