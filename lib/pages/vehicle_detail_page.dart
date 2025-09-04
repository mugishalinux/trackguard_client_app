import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../models/vehicle.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';
import 'request_tracking_list_page.dart';

class VehicleDetailPage extends StatefulWidget {
  static const kPrimary = Color(0xFF3A7AFE);
  final Vehicle vehicle;

  const VehicleDetailPage({super.key, required this.vehicle});

  @override
  State<VehicleDetailPage> createState() => _VehicleDetailPageState();
}

class _VehicleDetailPageState extends State<VehicleDetailPage> {
  bool _tracking = false;

  Future<void> _startTracking() async {
    setState(() => _tracking = true);
    try {
      final profile = await AuthStorage.getProfile();
      final int userId = (profile?['id'] is int)
          ? profile!['id'] as int
          : int.tryParse('${profile?['id']}') ?? 0;

      if (userId == 0) {
        throw Exception('Missing user id');
      }

      final res = await ApiClient.I.dio.post(
        '/claim/create',
        data: {
          'userId': userId,
          'vehicleId': widget.vehicle.id,
        },
      );

      final msg = (res.data is Map && res.data['message'] != null)
          ? res.data['message'].toString()
          : 'Tracking request submitted';
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } on DioException catch (e) {
      final msg = e.response?.data is Map && e.response?.data['message'] != null
          ? e.response?.data['message'].toString()
          : (e.message ?? 'Failed to create tracking claim');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg!)));
        Navigator.pushReplacementNamed(
            context, RequestTrackingListPage.routeName);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _tracking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.vehicle.imagePath?.toString() ?? '';

    Widget infoCard(String title, String value, {IconData? icon}) {
      return Container(
        width: 110,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            if (icon != null)
              Icon(icon, color: VehicleDetailPage.kPrimary, size: 20),
            if (icon != null) const SizedBox(height: 6),
            Text(title, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Vehicle'),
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
            // big image from NETWORK (imagePath)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: imageUrl.isEmpty
                    ? Container(
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.directions_car_filled,
                            size: 64, color: Colors.black45),
                      )
                    : Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.broken_image,
                              size: 64, color: Colors.black45),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'Sport',
              style: TextStyle(
                color: VehicleDetailPage.kPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${widget.vehicle.model} ${widget.vehicle.year > 0 ? widget.vehicle.year : ''}'
                  .trim(),
              style: const TextStyle(
                fontSize: 20,
                color: Colors.black87,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  infoCard('Plate', widget.vehicle.plateNumber,
                      icon: Icons.pin),
                  const SizedBox(width: 12),
                  infoCard('Year',
                      widget.vehicle.year > 0 ? '${widget.vehicle.year}' : '-',
                      icon: Icons.schedule),
                  const SizedBox(width: 12),
                  infoCard('Status', '${widget.vehicle.status}',
                      icon: Icons.verified_outlined),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Track button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _tracking ? null : _startTracking,
                style: ButtonStyle(
                  backgroundColor:
                      MaterialStateProperty.all(VehicleDetailPage.kPrimary),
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
                child: _tracking
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Request for tracking'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
