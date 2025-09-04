import 'package:flutter/material.dart';
import 'package:trackguard_client_app/services/fcm.dart';
import 'package:trackguard_client_app/services/rnp_alert_poller.dart';
import 'package:trackguard_client_app/services/rnp_notification_poller.dart';
import '../services/auth_storage.dart';
import 'login_page.dart';

class SettingsPage extends StatefulWidget {
  static const routeName = '/settings';
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const kPrimary = Color(0xFF3A7AFE);

  bool _notifEnabled = true;   // Notification (ON in your mock)
  bool _updatesEnabled = false; // Updates (OFF in your mock)

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Logout')),
        ],
      ),
    );

    if (ok == true) {
      await AuthStorage.clear();
      await FcmService.unregisterToken();
      RnpAlertPoller.stop();
      RnpNotificationPoller.stop();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, LoginPage.routeName, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget sectionHeader(IconData icon, String text) {
      return Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: kPrimary.withOpacity(.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: kPrimary, size: 24),
          ),
          const SizedBox(width: 12),
          Text(
            text,
            style: theme.textTheme.titleLarge?.copyWith(
              color: kPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    Widget bigItem(String label, {VoidCallback? onTap}) {
      return InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      );
    }

    Widget toggleRow(String label, bool value, ValueChanged<bool> onChanged) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ),
            Switch.adaptive(
              value: value,
              activeColor: kPrimary,
              onChanged: onChanged,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Big title
              Text(
                'Settings',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: kPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 28),

              // Account section
              sectionHeader(Icons.manage_accounts_rounded, 'Account'),
              const SizedBox(height: 14),
              bigItem('Edit Profile', onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Edit Profile coming soon')),
                );
              }),
              bigItem('Change Password', onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Change Password coming soon')),
                );
              }),
              bigItem('Logout', onTap: _logout),

              const SizedBox(height: 28),

              // Notification section
              sectionHeader(Icons.notifications_none_rounded, 'Notification'),
              const SizedBox(height: 14),
              toggleRow('Notification', _notifEnabled, (v) {
                setState(() => _notifEnabled = v);
              }),
              toggleRow('Updates', _updatesEnabled, (v) {
                setState(() => _updatesEnabled = v);
              }),
            ],
          ),
        ),
      ),
    );
  }
}
