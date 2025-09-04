import 'package:flutter/material.dart';
import 'package:trackguard_client_app/pages/reported_vehicles_page.dart';
import 'package:trackguard_client_app/services/rnp_alert_poller.dart';
import 'package:trackguard_client_app/services/rnp_notification_poller.dart';
import '../services/auth_storage.dart';
import 'relocate_me_page.dart';
import 'settings_page.dart';

class RnpHomePage extends StatefulWidget {
  static const routeName = '/rnp/home';
  const RnpHomePage({Key? key}) : super(key: key);

  @override
  State<RnpHomePage> createState() => _RnpHomePageState();
}

class _RnpHomePageState extends State<RnpHomePage> {
  static const kPrimary = Color(0xFF3A7AFE);
  String _names = '';

  @override
  void initState() {
    super.initState();
    _loadName();
    RnpNotificationPoller.start();
  }

  Future<void> _loadName() async {
    final p = await AuthStorage.getProfile();
    setState(() {
      _names =
          (p?['names'] ?? '${p?['firstName'] ?? ''} ${p?['lastName'] ?? ''}')
              .toString()
              .trim();
    });
  }

  Widget _tile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(28),
      onTap: onTap,
      child: Ink(
        width: 150,
        height: 150,
        decoration: BoxDecoration(
          color: kPrimary,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: Colors.white),
            const SizedBox(height: 12),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Header shape like your mock
    final header = Container(
      decoration: const BoxDecoration(
        color: kPrimary,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(48),
          bottomRight: Radius.circular(48),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              'Good Morning\n${_names.isEmpty ? 'Officer' : _names}',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600),
            ),
          ),
          const Icon(Icons.notifications_none, color: Colors.white),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            header,
            const SizedBox(height: 24),
            Expanded(
              child: Center(
                child: Wrap(
                  spacing: 24,
                  runSpacing: 24,
                  children: [
                    _tile(
                      icon: Icons.directions_car_filled_outlined,
                      label: 'Reported\nVehicles',
                      onTap: () => Navigator.pushNamed(
                          context, ReportedVehiclesPage.routeName),
                    ),
                    _tile(
                      icon: Icons.map_outlined,
                      label: 'Relocate Me',
                      onTap: () => Navigator.pushNamed(
                          context, RelocateMePage.routeName),
                    ),
                    _tile(
                      icon: Icons.settings,
                      label: 'Settings',
                      onTap: () =>
                          Navigator.pushNamed(context, SettingsPage.routeName),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
