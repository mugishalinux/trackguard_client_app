import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../models/vehicle.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';
import 'reported_vehicle_detail_page.dart';

class ReportedVehiclesPage extends StatefulWidget {
  static const routeName = '/rnp/reported';
  const ReportedVehiclesPage({Key? key}) : super(key: key);

  @override
  State<ReportedVehiclesPage> createState() => _ReportedVehiclesPageState();
}

class _ReportedVehiclesPageState extends State<ReportedVehiclesPage> {
  final TextEditingController _search = TextEditingController();

  bool _loading = true;
  String? _error;

  List<_ClaimLite> _all = [];
  List<_ClaimLite> _filtered = [];

  static const kPrimary = Color(0xFF3A7AFE);

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await AuthStorage.getProfile();
      final rnpId = (profile?['id'] is int)
          ? profile!['id'] as int
          : int.tryParse('${profile?['id']}') ?? 0;

      if (rnpId <= 0) {
        throw Exception('Invalid user session.');
      }

      final res = await ApiClient.I.dio.get(
        '/claim/get/claims/assigned/user/$rnpId',
      );

      final data = res.data;
      if (data is! List) {
        throw Exception('Unexpected response format.');
      }

      final list = data
          .map<_ClaimLite>((e) => _ClaimLite.fromJson(e as Map<String, dynamic>))
          .where((c) => c.vehicle != null)
          .toList();

      setState(() {
        _all = list;
        _applyFilter();
      });
    } on DioException catch (e) {
      setState(() {
        _error = (e.response?.data is Map && e.response?.data['message'] != null)
            ? e.response?.data['message'].toString()
            : (e.message ?? 'Failed to load claims');
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  void _applyFilter() {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) {
      _filtered = List.of(_all);
    } else {
      _filtered = _all.where((c) {
        final v = c.vehicle!;
        final model = (v.model ?? '').toLowerCase();
        final plate = (v.plateNumber ?? '').toLowerCase();
        return model.contains(q) || plate.contains(q);
      }).toList();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('All Vehicles Claimed'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.notifications_none),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetch,
        child: Column(
          children: [
            // search
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => _applyFilter(),
                decoration: InputDecoration(
                  hintText: 'Search car via plate number…',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: const Color(0xFFF2F4F7),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : (_error != null)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        )
                      : (_filtered.isEmpty)
                          ? const Center(
                              child: Text('No reported vehicles found.'),
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: _filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (_, i) {
                                final c = _filtered[i];
                                final v = c.vehicle!;
                                return _VehicleTile(
                                  model: v.model ?? '—',
                                  plate: v.plateNumber ?? '—',
                                  statusText: 'Missing',
                                  imageUrl: v.imagePath,
                                  onView: () {
                                    Navigator.pushNamed(
                                      context,
                                      ReportedVehicleDetailPage.routeName,
                                      arguments: ReportedVehicleDetailArgs(
                                        claimId: c.id,
                                        vehicle: v,
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VehicleTile extends StatelessWidget {
  final String model;
  final String plate;
  final String statusText;
  final String? imageUrl;
  final VoidCallback onView;

  const _VehicleTile({
    Key? key,
    required this.model,
    required this.plate,
    required this.statusText,
    required this.onView,
    this.imageUrl,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 68,
            height: 48,
            child: (imageUrl != null && imageUrl!.trim().isNotEmpty)
                ? Image.network(
                    imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: const Color(0xFFF2F4F7),
                      child: const Icon(Icons.directions_car),
                    ),
                  )
                : Container(
                    color: const Color(0xFFF2F4F7),
                    child: const Icon(Icons.directions_car),
                  ),
          ),
        ),
        title: Text(
          model,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plate, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 2),
              Text(
                'Status: $statusText',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        trailing: ElevatedButton(
          onPressed: onView,
          child: const Text('View'),
        ),
      ),
    );

    return Material(color: Colors.transparent, child: card);
  }
}

/// Minimal claim model for this screen only
class _ClaimLite {
  final int id;
  final Vehicle? vehicle;

  _ClaimLite({required this.id, required this.vehicle});

  factory _ClaimLite.fromJson(Map<String, dynamic> json) {
    final vJson = json['vehicle'] as Map<String, dynamic>?;
    return _ClaimLite(
      id: (json['id'] is int) ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      vehicle: (vJson != null) ? Vehicle.fromJson(vJson) : null,
    );
  }
}
