import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../services/api_client.dart';

class TrackVehicleArgs {
  final int vehicleId;
  final String? title;
  TrackVehicleArgs({required this.vehicleId, this.title});
}

class TrackVehiclePage extends StatefulWidget {
  static const routeName = '/rnp/track';
  const TrackVehiclePage({Key? key}) : super(key: key);

  @override
  State<TrackVehiclePage> createState() => _TrackVehiclePageState();
}

class _TrackVehiclePageState extends State<TrackVehiclePage> with TickerProviderStateMixin {
  final _mapCtl = Completer<GoogleMapController>();
  Timer? _pollTimer;
  
  // Animation controller for smooth movement
  AnimationController? _animationController;
  Animation<double>? _animation;

  // map
  static const _initialCenter = LatLng(-1.9536, 30.0606); // Kigali
  double _zoom = 17.0;
  bool _follow = true;

  // Custom car icon
  BitmapDescriptor? _carIcon;
  
  // Current and target positions for animation
  LatLng? _currentPosition;
  LatLng? _targetPosition;
  double _currentHeading = 0.0;
  
  // Trail of positions
  final List<LatLng> _trail = <LatLng>[];
  
  // Markers
  Set<Marker> get _markers {
    final markers = <Marker>{};
    
    // Add vehicle marker if position exists
    if (_currentPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('vehicle'),
          position: _currentPosition!,
          icon: _carIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          rotation: _currentHeading,
          anchor: const Offset(0.5, 0.5),
          flat: true,
          zIndex: 999,
        ),
      );
    }
    
    // Add position indicators along the trail
    if (_trail.length > 1) {
      for (int i = _trail.length - 2; i >= 0 && i >= _trail.length - 10; i--) {
        final opacity = (1.0 - (((_trail.length - 1) - i) / 10.0)).clamp(0.2, 1.0);
        markers.add(
          Marker(
            markerId: MarkerId('trail_$i'),
            position: _trail[i],
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),
            alpha: opacity,
            anchor: const Offset(0.5, 0.5),
            zIndex: i.toDouble(),
          ),
        );
      }
    }
    
    return markers;
  }
  
  // Polylines for the route
  Set<Polyline> get _polylines {
    final polylines = <Polyline>{};
    
    if (_trail.length > 1) {
      // Main trail line
      polylines.add(
        Polyline(
          polylineId: const PolylineId('main_trail'),
          points: _trail,
          width: 5,
          color: Colors.blue,
          geodesic: true,
          patterns: [],
        ),
      );
      
      // Animated dashed line for recent path
      if (_trail.length > 2) {
        final recentPath = _trail.sublist(
          (_trail.length - 5).clamp(0, _trail.length - 1),
          _trail.length,
        );
        polylines.add(
          Polyline(
            polylineId: const PolylineId('recent_trail'),
            points: recentPath,
            width: 3,
            color: Colors.lightBlueAccent,
            patterns: [
              PatternItem.dash(10),
              PatternItem.gap(5),
            ],
          ),
        );
      }
    }
    
    return polylines;
  }

  // UI state
  String? _status;
  int _updateCount = 0;
  DateTime? _lastUpdateTime;
  double? _speed;

  // Poll interval
  static const Duration _pollInterval = Duration(seconds: 1);

  @override
  void initState() {
    super.initState();
    print('[TRACK] ════════════════════════════════════');
    print('[TRACK] Initializing Vehicle Tracking Page');
    print('[TRACK] ════════════════════════════════════');
    
    _createCarIcon();
    
    // Initialize animation controller
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    
    _animation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController!,
      curve: Curves.linear,
    ));
    
    _animation!.addListener(() {
      if (_currentPosition != null && _targetPosition != null) {
        setState(() {
          _currentPosition = _interpolateLatLng(
            _currentPosition!,
            _targetPosition!,
            _animation!.value,
          );
        });
      }
    });
    
    // Start polling after widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startPolling();
    });
  }

  @override
  void dispose() {
    print('[TRACK] Disposing tracker page');
    _pollTimer?.cancel();
    _animationController?.dispose();
    super.dispose();
  }

  // Create a custom car icon using Canvas
  Future<void> _createCarIcon() async {
    print('[TRACK] Creating custom car icon...');
    
    try {
      final pictureRecorder = ui.PictureRecorder();
      final canvas = Canvas(pictureRecorder);
      const size = 80.0;
      
      // Draw car body
      final bodyPaint = Paint()
        ..color = Colors.blue.shade700
        ..style = PaintingStyle.fill;
      
      final bodyPath = Path()
        ..moveTo(size * 0.5, size * 0.1) // Front point
        ..lineTo(size * 0.7, size * 0.3)
        ..lineTo(size * 0.7, size * 0.7)
        ..lineTo(size * 0.5, size * 0.9)
        ..lineTo(size * 0.3, size * 0.7)
        ..lineTo(size * 0.3, size * 0.3)
        ..close();
      
      canvas.drawPath(bodyPath, bodyPaint);
      
      // Draw windshield
      final windshieldPaint = Paint()
        ..color = Colors.lightBlue.shade200
        ..style = PaintingStyle.fill;
      
      final windshieldPath = Path()
        ..moveTo(size * 0.5, size * 0.2)
        ..lineTo(size * 0.6, size * 0.3)
        ..lineTo(size * 0.6, size * 0.4)
        ..lineTo(size * 0.5, size * 0.35)
        ..lineTo(size * 0.4, size * 0.4)
        ..lineTo(size * 0.4, size * 0.3)
        ..close();
      
      canvas.drawPath(windshieldPath, windshieldPaint);
      
      // Draw direction indicator (arrow at front)
      final arrowPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      
      final arrowPath = Path()
        ..moveTo(size * 0.5, size * 0.05)
        ..lineTo(size * 0.55, size * 0.15)
        ..lineTo(size * 0.45, size * 0.15)
        ..close();
      
      canvas.drawPath(arrowPath, arrowPaint);
      
      final picture = pictureRecorder.endRecording();
      final image = await picture.toImage(size.toInt(), size.toInt());
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      
      if (bytes != null) {
        final customIcon = BitmapDescriptor.fromBytes(bytes.buffer.asUint8List());
        setState(() {
          _carIcon = customIcon;
        });
        print('[TRACK] Custom car icon created successfully');
      }
    } catch (e) {
      print('[TRACK] Error creating car icon: $e');
      // Fallback to default marker
      setState(() {
        _carIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
      });
    }
  }

  void _startPolling() {
    print('[TRACK] ▶️ Starting location polling (every ${_pollInterval.inSeconds} second)');
    _pollTimer?.cancel();
    _fetchLocation(); // Run immediately
    _pollTimer = Timer.periodic(_pollInterval, (_) => _fetchLocation());
  }

  Future<void> _fetchLocation() async {
    if (!mounted) return;

    final args = ModalRoute.of(context)?.settings.arguments as TrackVehicleArgs?;
    if (args == null) return;

    final vehicleId = args.vehicleId;
    _updateCount++;
    
    final now = DateTime.now();
    print('\n[TRACK] ═══════════════════════════════════════');
    print('[TRACK] 📍 FETCH #$_updateCount at ${now.hour}:${now.minute}:${now.second}');
    print('[TRACK] Vehicle ID: $vehicleId');
    
    if (_lastUpdateTime != null) {
      final elapsed = now.difference(_lastUpdateTime!).inMilliseconds;
      print('[TRACK] ⏱️ Time since last: ${elapsed}ms');
    }
    _lastUpdateTime = now;

    try {
      // Make API call
      print('[TRACK] 🌐 Calling API: /vehicle/location/retrive/$vehicleId');
      final response = await ApiClient.I.dio.get('/vehicle/location/retrive/$vehicleId');
      
      print('[TRACK] ✅ Response received');
      print('[TRACK] Type: ${response.data.runtimeType}');
      print('[TRACK] Data: ${response.data}');

      if (response.data == null) {
        print('[TRACK] ❌ Null response');
        setState(() => _status = '⏳ Waiting for GPS signal...');
        return;
      }

      // Parse response
      dynamic jsonData;
      if (response.data is String) {
        final str = (response.data as String).trim();
        if (str.toLowerCase() == 'no data' || str.isEmpty) {
          setState(() => _status = '📡 Waiting for vehicle data...');
          return;
        }
        try {
          jsonData = jsonDecode(str);
        } catch (e) {
          print('[TRACK] ❌ JSON parse error: $e');
          setState(() => _status = '❌ Invalid data format');
          return;
        }
      } else if (response.data is Map) {
        jsonData = response.data;
      } else {
        print('[TRACK] ❌ Unknown data type');
        setState(() => _status = '❌ Unexpected response');
        return;
      }

      await _processLocationUpdate(jsonData);

    } catch (e) {
      print('[TRACK] ❌ Error: $e');
      setState(() => _status = '⚠️ Connection error');
    }
  }

  Future<void> _processLocationUpdate(Map<String, dynamic> data) async {
    print('[TRACK] 🔄 Processing location data...');
    
    // Parse coordinates
    final lat = _parseDouble(data['latitude']);
    final lng = _parseDouble(data['longitude']);
    final heading = _parseDouble(data['heading']) ?? _currentHeading;
    final speed = _parseDouble(data['speed']);
    
    print('[TRACK] 📍 Parsed: lat=$lat, lng=$lng, heading=$heading, speed=$speed');

    if (lat == null || lng == null) {
      print('[TRACK] ❌ Invalid coordinates');
      setState(() => _status = '❌ Invalid GPS data');
      return;
    }

    // Validate coordinate ranges
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      print('[TRACK] ❌ Coordinates out of range');
      return;
    }

    final newPosition = LatLng(lat, lng);
    print('[TRACK] 🎯 New position: ${newPosition.latitude}, ${newPosition.longitude}');

    // Update status
    String statusMsg = '✅ Live';
    if (speed != null && speed > 0) {
      _speed = speed;
      statusMsg += ' • ${speed.toStringAsFixed(1)} km/h';
    }
    statusMsg += ' • Updates: $_updateCount';
    setState(() => _status = statusMsg);

    // Handle position update
    if (_currentPosition == null) {
      // First position
      print('[TRACK] 🚗 Initial position set');
      _currentPosition = newPosition;
      _currentHeading = heading;
      _trail.add(newPosition);
      
      if (_mapCtl.isCompleted) {
        final controller = await _mapCtl.future;
        controller.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: newPosition,
              zoom: _zoom,
              bearing: heading,
              tilt: 45,
            ),
          ),
        );
      }
      setState(() {});
    } else {
      // Calculate distance
      final distance = _calculateDistance(_currentPosition!, newPosition);
      print('[TRACK] 📏 Distance from last: ${distance.toStringAsFixed(2)}m');

      if (distance > 0.5) { // Only update if moved more than 0.5m
        // Animate to new position
        _targetPosition = newPosition;
        _currentHeading = heading != 0 ? heading : _calculateBearing(_currentPosition!, newPosition);
        
        // Add to trail
        _trail.add(newPosition);
        if (_trail.length > 100) {
          _trail.removeAt(0);
        }
        
        // Start smooth animation
        print('[TRACK] 🎬 Starting movement animation');
        _animateVehicle(newPosition);
        
        // Update camera if following
        if (_follow && _mapCtl.isCompleted) {
          final controller = await _mapCtl.future;
          controller.animateCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: newPosition,
                zoom: _zoom,
                bearing: _currentHeading,
                tilt: 45,
              ),
            ),
          );
        }
      } else {
        print('[TRACK] 📍 Position unchanged (distance < 0.5m)');
      }
    }
  }

  void _animateVehicle(LatLng target) {
    if (_animationController == null) return;
    
    _targetPosition = target;
    _animationController!.forward(from: 0.0);
    
    // After animation completes, update current position
    _animationController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _currentPosition = target;
      }
    });
  }

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  double _calculateDistance(LatLng p1, LatLng p2) {
    const earthRadius = 6371000.0;
    final dLat = _toRadians(p2.latitude - p1.latitude);
    final dLon = _toRadians(p2.longitude - p1.longitude);
    
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(p1.latitude)) *
        math.cos(_toRadians(p2.latitude)) *
        math.sin(dLon / 2) *
        math.sin(dLon / 2);
    
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  double _calculateBearing(LatLng from, LatLng to) {
    final dLon = _toRadians(to.longitude - from.longitude);
    final lat1 = _toRadians(from.latitude);
    final lat2 = _toRadians(to.latitude);
    
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    
    final bearing = math.atan2(y, x);
    return (_toDegrees(bearing) + 360) % 360;
  }

  LatLng _interpolateLatLng(LatLng from, LatLng to, double t) {
    final lat = from.latitude + (to.latitude - from.latitude) * t;
    final lng = from.longitude + (to.longitude - from.longitude) * t;
    return LatLng(lat, lng);
  }

  double _toRadians(double degrees) => degrees * math.pi / 180.0;
  double _toDegrees(double radians) => radians * 180.0 / math.pi;

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments as TrackVehicleArgs?;
    final title = args?.title ?? 'Live Vehicle Tracking';

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 18)),
            if (_status != null)
              Text(
                _status!,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          // Follow mode toggle
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: _follow ? Colors.green : Colors.grey.shade600,
              borderRadius: BorderRadius.circular(20),
            ),
            child: IconButton(
              icon: Icon(
                _follow ? Icons.gps_fixed : Icons.gps_not_fixed,
                color: Colors.white,
              ),
              onPressed: () {
                setState(() => _follow = !_follow);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_follow ? '📍 Auto-follow ON' : '📍 Auto-follow OFF'),
                    duration: const Duration(seconds: 1),
                    backgroundColor: _follow ? Colors.green : Colors.grey,
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Google Map
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _initialCenter,
              zoom: _zoom,
              tilt: 45,
            ),
            onMapCreated: (controller) {
              if (!_mapCtl.isCompleted) {
                _mapCtl.complete(controller);
                print('[TRACK] ✅ Map controller ready');
                
                // Set map style for better visibility
                controller.setMapStyle('''[
                  {
                    "featureType": "poi",
                    "elementType": "labels",
                    "stylers": [{"visibility": "off"}]
                  }
                ]''');
              }
            },
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: true,
            mapToolbarEnabled: false,
            compassEnabled: true,
            trafficEnabled: true,
            buildingsEnabled: true,
            mapType: MapType.normal,
            onCameraMove: (position) {
              _zoom = position.zoom;
            },
          ),
          
          // Top info card
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Card(
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    colors: [Colors.blue.shade600, Colors.blue.shade400],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.directions_car,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Vehicle #${args?.vehicleId ?? 'Unknown'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _currentPosition != null 
                                      ? Colors.greenAccent 
                                      : Colors.orange,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _currentPosition != null 
                                    ? 'Tracking Active' 
                                    : 'Acquiring Signal...',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          if (_speed != null && _speed! > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '🚗 ${_speed!.toStringAsFixed(1)} km/h',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        Text(
                          '$_updateCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'Updates',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          
          // Debug panel (only in debug mode)
          if (kDebugMode)
            Positioned(
              bottom: 100,
              left: 16,
              child: Card(
                color: Colors.black87,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'DEBUG INFO',
                        style: TextStyle(
                          color: Colors.greenAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Polls: $_updateCount',
                        style: const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                      Text(
                        'Trail: ${_trail.length} pts',
                        style: const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                      if (_currentPosition != null)
                        Text(
                          'Lat: ${_currentPosition!.latitude.toStringAsFixed(6)}',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      if (_currentPosition != null)
                        Text(
                          'Lng: ${_currentPosition!.longitude.toStringAsFixed(6)}',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      Text(
                        'Heading: ${_currentHeading.toStringAsFixed(1)}°',
                        style: const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      
      // Floating action buttons
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Manual refresh
          FloatingActionButton(
            heroTag: 'refresh',
            onPressed: () {
              _fetchLocation();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('🔄 Refreshing location...'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
            backgroundColor: Colors.orange,
            mini: true,
            child: const Icon(Icons.refresh, color: Colors.white),
          ),
          const SizedBox(height: 8),
          // Center on vehicle
          FloatingActionButton(
            heroTag: 'center',
            onPressed: () async {
              if (_currentPosition != null && _mapCtl.isCompleted) {
                final controller = await _mapCtl.future;
                await controller.animateCamera(
                  CameraUpdate.newCameraPosition(
                    CameraPosition(
                      target: _currentPosition!,
                      zoom: 17,
                      bearing: _currentHeading,
                      tilt: 45,
                    ),
                  ),
                );
                setState(() => _follow = true);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('⚠️ No vehicle location yet'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            backgroundColor: Colors.blue,
            child: const Icon(Icons.my_location, color: Colors.white),
          ),
        ],
      ),
    );
  }
}