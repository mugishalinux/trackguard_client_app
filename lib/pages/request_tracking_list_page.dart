import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:trackguard_client_app/pages/vehicle_track_page.dart';
import '../models/vehicle.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';
import 'vehicle_detail_page.dart';

class RequestTrackingListPage extends StatefulWidget {
  static const routeName = '/requests/tracking';
  const RequestTrackingListPage({super.key});

  @override
  State<RequestTrackingListPage> createState() =>
      _RequestTrackingListPageState();
}

class _RequestTrackingListPageState extends State<RequestTrackingListPage> {
  static const kPrimary = Color(0xFF3A7AFE);

  bool _loading = false;
  List<_ReportedClaim> _items = [];

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final profile = await AuthStorage.getProfile();
      final int userId = (profile?['id'] is int)
          ? profile!['id'] as int
          : int.tryParse('${profile?['id']}') ?? 0;

      final res = await ApiClient.I.dio.get('/claim/reported/by/user/$userId');
      final list = (res.data as List).map((e) {
        final m = e as Map<String, dynamic>;
        final v = Vehicle.fromJson(m['vehicle'] as Map<String, dynamic>);
        return _ReportedClaim(
          id: m['id'] as int,
          vehicle: v,
          caseStatus: (m['caseStatus'] ?? '').toString(),
          createdAt: DateTime.tryParse((m['created_at'] ?? '').toString()),
        );
      }).toList();

      if (mounted) setState(() => _items = list);
    } on DioException catch (e) {
      final msg = e.response?.data is Map && e.response?.data['message'] != null
          ? e.response?.data['message'].toString()
          : (e.message ?? 'Failed to load requests');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg!)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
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
        title: const Text('Request Tracking List'),
      ),
      body: RefreshIndicator(
        onRefresh: _fetch,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : (_items.isEmpty)
                ? ListView(
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('No tracking requests yet')),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final item = _items[i];
                      final v = item.vehicle;

                      return Material(
                        color: Colors.white,
                        elevation: 0,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                            color: Colors.white,
                          ),
                          child: Row(
                            children: [
                              // Thumbnail from NETWORK (vehicle.imagePath)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: (v.imagePath != null &&
                                        v.imagePath!.isNotEmpty)
                                    ? Image.network(
                                        v.imagePath!,
                                        width: 74,
                                        height: 54,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 74,
                                          height: 54,
                                          color: Colors.grey.shade200,
                                          child: const Icon(Icons.broken_image,
                                              color: Colors.black45),
                                        ),
                                      )
                                    : Container(
                                        width: 74,
                                        height: 54,
                                        color: Colors.grey.shade200,
                                        child: const Icon(
                                            Icons.directions_car_filled,
                                            color: Colors.black45),
                                      ),
                              ),
                              const SizedBox(width: 12),

                              // Title
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(v.model,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black87,
                                        )),
                                    const SizedBox(height: 4),
                                    Text(v.plateNumber,
                                        style: const TextStyle(
                                            color: Colors.black54)),
                                  ],
                                ),
                              ),

                              // View button
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => VehicleTrackPage(
                                          vehicle:
                                              v), // <-- go to live map page
                                    ),
                                  );
                                },
                                style: ButtonStyle(
                                  backgroundColor:
                                      MaterialStateProperty.all(kPrimary),
                                  foregroundColor:
                                      MaterialStateProperty.all(Colors.white),
                                  padding: MaterialStateProperty.all(
                                    const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 10),
                                  ),
                                  shape: MaterialStateProperty.all(
                                    RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                  ),
                                ),
                                child: const Text('Track'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class _ReportedClaim {
  final int id;
  final Vehicle vehicle;
  final String caseStatus;
  final DateTime? createdAt;

  _ReportedClaim({
    required this.id,
    required this.vehicle,
    required this.caseStatus,
    required this.createdAt,
  });
}
