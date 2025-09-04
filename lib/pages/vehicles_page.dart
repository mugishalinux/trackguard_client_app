import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../models/vehicle.dart';
import '../services/api_client.dart';
import '../services/auth_storage.dart';
import 'add_vehicle_page.dart';
import 'vehicle_detail_page.dart';

class VehiclesPage extends StatefulWidget {
  static const routeName = '/vehicles';
  const VehiclesPage({super.key});

  @override
  State<VehiclesPage> createState() => _VehiclesPageState();
}

class _VehiclesPageState extends State<VehiclesPage> {
  static const kPrimary = Color(0xFF3A7AFE);
  final _search = TextEditingController();

  List<Vehicle> _all = [];
  List<Vehicle> _filtered = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetch();
    _search.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _search.removeListener(_applyFilter);
    _search.dispose();
    super.dispose();
  }

  void _applyFilter() {
    final q = _search.text.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = List.from(_all);
      } else {
        _filtered = _all.where((v) {
          return v.model.toLowerCase().contains(q) ||
              v.plateNumber.toLowerCase().contains(q) ||
              '${v.year}'.contains(q);
        }).toList();
      }
    });
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final profile = await AuthStorage.getProfile();
      final int userId = (profile?['id'] is int)
          ? profile!['id'] as int
          : int.tryParse('${profile?['id']}') ?? 0;

      final res = await ApiClient.I.dio.get('/vehicle/per/user/$userId');
      final list = (res.data as List)
          .map((e) => Vehicle.fromJson(e as Map<String, dynamic>))
          .toList();

      _all = list;
      _applyFilter();
    } on DioException catch (e) {
      final msg = e.response?.data is Map && e.response?.data['message'] != null
          ? e.response?.data['message'].toString()
          : (e.message ?? 'Failed to fetch vehicles');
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

  Future<void> _goAdd() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddVehiclePage()),
    );
    if (created == true) {
      _fetch();
    }
  }

  void _openDetails(Vehicle v) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VehicleDetailPage(vehicle: v)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Vehicles'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.notifications_none, color: Colors.black87),
          ),
        ],
      ),
      body: Column(
        children: [
          // search
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'search your car',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: const Color(0xFFF2F4F7),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: kPrimary, width: 1.4),
                ),
              ),
            ),
          ),

          // header + add
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Text('All Vehicles',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.black87,
                      fontWeight: FontWeight.w700,
                    )),
                const Spacer(),
                ElevatedButton(
                  onPressed: _goAdd,
                  style: ButtonStyle(
                    backgroundColor: MaterialStateProperty.all(kPrimary),
                    foregroundColor: MaterialStateProperty.all(Colors.white),
                    padding: MaterialStateProperty.all(
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    ),
                    shape: MaterialStateProperty.all(
                      RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  child: const Text('Add New'),
                ),
              ],
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetch,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      itemCount: _filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final v = _filtered[i];
                        return _VehicleItem(
                          vehicle: v,
                          onView: () => _openDetails(v), // single action
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleItem extends StatelessWidget {
  static const kPrimary = Color(0xFF3A7AFE);
  final Vehicle vehicle;
  final VoidCallback onView;

  const _VehicleItem({required this.vehicle, required this.onView});

  @override
  Widget build(BuildContext context) {
    final imageUrl = vehicle.imagePath?.toString() ?? '';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
          color: Colors.white,
        ),
        child: Row(
          children: [
            // thumbnail from NETWORK (imagePath)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 84,
                height: 56,
                child: imageUrl.isEmpty
                    ? Container(
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.directions_car_filled,
                            color: Colors.black45),
                      )
                    : Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.broken_image,
                              color: Colors.black45),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),

            // texts
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vehicle.model,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      )),
                  const SizedBox(height: 4),
                  Text(
                    vehicle.plateNumber,
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),

            // single "View" button
            OutlinedButton(
              onPressed: onView,
              style: ButtonStyle(
                side: MaterialStateProperty.all(
                  BorderSide(color: Theme.of(context).colorScheme.primary),
                ),
                foregroundColor: MaterialStateProperty.all(
                  Theme.of(context).colorScheme.primary,
                ),
                shape: MaterialStateProperty.all(
                  RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              child: const Text('View'),
            ),
          ],
        ),
      ),
    );
  }
}
