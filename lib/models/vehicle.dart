class Vehicle {
  final int id;
  final String model;
  final String plateNumber;
  final int year;
  final String imagePath;
  final int status;
  final dynamic location;

  Vehicle({
    required this.id,
    required this.model,
    required this.plateNumber,
    required this.year,
    required this.imagePath,
    required this.status,
    this.location,
  });

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
    id: j['id'] ?? 0,
    model: (j['model'] ?? '').toString(),
    plateNumber: (j['plateNumber'] ?? '').toString(),
    year: j['year'] is int ? j['year'] : int.tryParse('${j['year']}') ?? 0,
    imagePath: (j['imagePath'] ?? '').toString(),
    status: j['status'] is int ? j['status'] : int.tryParse('${j['status']}') ?? 0,
    location: j['location'],
  );
}
