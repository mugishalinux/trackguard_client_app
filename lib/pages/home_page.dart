import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:trackguard_client_app/pages/set_parking_page.dart';
import 'package:trackguard_client_app/pages/settings_page.dart';
import 'package:trackguard_client_app/pages/vehicles_page.dart';
import 'package:trackguard_client_app/pages/request_tracking_list_page.dart';

import 'package:trackguard_client_app/services/alert_poller.dart';
import '../services/auth_storage.dart';
import 'login_page.dart';

class HomePage extends StatefulWidget {
  static const routeName = '/home';
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const kPrimary = Color(0xFF3A7AFE);
  String _names = 'User';

  @override
  void initState() {
    super.initState();
    // Poller already started in main(), but calling start() is safe (it cancels previous timer)
    AlertPoller.start();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final p = await AuthStorage.getProfile();
    if (!mounted) return;
    setState(() {
      _names = (p?['names'] as String?)?.trim().isNotEmpty == true ? p!['names'] as String : 'User';
    });
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  void _notReady(String name) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name coming soon')));
  }

  Future<void> _logout() async {
    await AuthStorage.clear();
    AlertPoller.stop();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, LoginPage.routeName, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    final tiles = [
      _DashboardTileData(
        title: 'Vehicles',
        asset: 'assets/images/vehicle.png',
        onTap: () => Navigator.pushNamed(context, VehiclesPage.routeName),
      ),
      _DashboardTileData(
        title: 'Track Vehicle',
        asset: 'assets/images/map.png',
        onTap: () => Navigator.pushNamed(context, RequestTrackingListPage.routeName),
      ),
      _DashboardTileData(
        title: 'Set Car Position',
        asset: 'assets/images/parking.png',
        onTap: () => Navigator.pushNamed(context, SetParkingPage.routeName),
      ),
      _DashboardTileData(
        title: 'Settings',
        asset: 'assets/images/setting_image.png',
        onTap: () => Navigator.pushNamed(context, SettingsPage.routeName),
      ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(top: topInset + 20, left: 20, right: 20, bottom: 100),
                decoration: const BoxDecoration(
                  color: kPrimary,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(48),
                    bottomRight: Radius.circular(48),
                  ),
                ),
                child: Stack(
                  children: [
                    const SizedBox(height: 60),
                    Padding(
                      padding: const EdgeInsets.only(top: 60, left: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_greeting(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              )),
                          const SizedBox(height: 4),
                          Text(_names,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              )),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton(
                        onPressed: () => _notReady('Notifications'),
                        icon: const Icon(Icons.notifications_none, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 20,
                  runSpacing: 20,
                  children: tiles.map((t) => _DashboardTile(data: t, color: kPrimary)).toList(),
                ),
              ),
              const SizedBox(height: 24),
              TextButton(onPressed: _logout, child: const Text('Logout')),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardTileData {
  final String title;
  final String asset;
  final VoidCallback onTap;
  _DashboardTileData({required this.title, required this.asset, required this.onTap});
}

class _DashboardTile extends StatelessWidget {
  final _DashboardTileData data;
  final Color color;
  const _DashboardTile({required this.data, required this.color});

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.of(context).size.width - 20 * 2 - 20) / 2;

    return GestureDetector(
      onTap: data.onTap,
      child: Container(
        width: width,
        height: 150,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [BoxShadow(color: color.withOpacity(0.20), blurRadius: 14, offset: const Offset(0, 8))],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Center(
                  child: Image.asset(data.asset, width: 74, height: 74, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 8),
              Text(data.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}
