import 'package:flutter/material.dart';

// Pages
import 'package:trackguard_client_app/pages/add_vehicle_page.dart';
import 'package:trackguard_client_app/pages/relocate_me_page.dart';
import 'package:trackguard_client_app/pages/reported_vehicle_detail_page.dart';
import 'package:trackguard_client_app/pages/reported_vehicles_page.dart';
import 'package:trackguard_client_app/pages/request_tracking_list_page.dart';
import 'package:trackguard_client_app/pages/rnp_home_page.dart';
import 'package:trackguard_client_app/pages/set_parking_page.dart';
import 'package:trackguard_client_app/pages/settings_page.dart';
import 'package:trackguard_client_app/pages/track_vehicle_page.dart';
import 'package:trackguard_client_app/pages/vehicles_page.dart';
import 'package:trackguard_client_app/pages/welcome.dart';
import 'pages/splash_page.dart';
import 'pages/login_page.dart';
import 'pages/signup_page.dart';
import 'pages/home_page.dart';

// Poller (alerts + vibration + local notifications)
import 'services/alert_poller.dart';

/// A global navigator key so AlertPoller can navigate (e.g., back to Home)
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Allow AlertPoller to navigate using the app's navigator
  AlertPoller.attachNavigator(appNavigatorKey);

  // Start the background poller (it no-ops if user not logged in or not 'client')
  await AlertPoller.start();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'Claims App',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF3A7AFE),
        useMaterial3: true,
      ),
      initialRoute: SplashPage.routeName,
      routes: {
        SplashPage.routeName: (_) => const SplashPage(),
        WelcomePage.routeName: (_) => const WelcomePage(),
        LoginPage.routeName: (_) => const LoginPage(),
        SignUpPage.routeName: (_) => const SignUpPage(),
        HomePage.routeName: (_) => const HomePage(),
        VehiclesPage.routeName: (_) => const VehiclesPage(),
        AddVehiclePage.routeName: (_) => const AddVehiclePage(),
        SettingsPage.routeName: (_) => const SettingsPage(),
        RequestTrackingListPage.routeName: (_) =>
            const RequestTrackingListPage(),
        SetParkingPage.routeName: (_) => const SetParkingPage(),
        RnpHomePage.routeName: (_) => const RnpHomePage(),
        RelocateMePage.routeName: (_) => const RelocateMePage(),
        ReportedVehiclesPage.routeName: (_) => const ReportedVehiclesPage(),
        ReportedVehicleDetailPage.routeName: (_) =>
            const ReportedVehicleDetailPage(),
        TrackVehiclePage.routeName: (_) => const TrackVehiclePage(),
      },
    );
  }
}
