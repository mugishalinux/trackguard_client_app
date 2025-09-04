import 'package:flutter/material.dart';
import 'package:trackguard_client_app/pages/track_vehicle_page.dart';
import '../models/vehicle.dart';

class ReportedVehicleDetailArgs {
  final int claimId;
  final Vehicle vehicle;
  ReportedVehicleDetailArgs({required this.claimId, required this.vehicle});
}

class ReportedVehicleDetailPage extends StatelessWidget {
  static const routeName = '/rnp/reported/detail';
  const ReportedVehicleDetailPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as ReportedVehicleDetailArgs;
    final v = args.vehicle;

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Back'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.notifications_none),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Big car image
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 320,
                  height: 180,
                  child: (v.imagePath != null && v.imagePath!.trim().isNotEmpty)
                      ? Image.network(
                          v.imagePath!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFFF2F4F7),
                            child: const Icon(Icons.directions_car, size: 48),
                          ),
                        )
                      : Container(
                          color: const Color(0xFFF2F4F7),
                          child: const Icon(Icons.directions_car, size: 48),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            Text(
              v.model ?? '—',
              style: const TextStyle(
                color: Color(0xFF3A7AFE),
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              v.plateNumber ?? '—',
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),

            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _InfoChip(labelTop: 'People', labelBottom: '—'),
                _InfoChip(
                    labelTop: 'Year', labelBottom: (v.year?.toString() ?? '—')),
              ],
            ),

            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  final args = ModalRoute.of(context)!.settings.arguments
                      as ReportedVehicleDetailArgs;
                  Navigator.of(context).pushNamed(
                    TrackVehiclePage.routeName,
                    arguments: TrackVehicleArgs(
                      vehicleId: args.vehicle.id!, // ensure vehicle.id is set
                      title: args.vehicle.plateNumber ?? 'Tracking',
                    ),
                  );
                },
                child: const Text('Track'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String labelTop;
  final String labelBottom;

  const _InfoChip({required this.labelTop, required this.labelBottom});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7F9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            labelTop,
            style: const TextStyle(fontSize: 13, color: Colors.black54),
          ),
          const SizedBox(height: 6),
          Text(
            labelBottom,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
