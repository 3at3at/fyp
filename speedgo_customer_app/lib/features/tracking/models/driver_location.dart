class DriverLocation {
  final int driverId;
  final String driverName;
  final double latitude;
  final double longitude;
  final double? speed;
  final String status;
  final DateTime lastUpdated;
  final int? distanceMeters;
  final int? etaMinutes;

  DriverLocation({
    required this.driverId,
    required this.driverName,
    required this.latitude,
    required this.longitude,
    this.speed,
    required this.status,
    required this.lastUpdated,
    this.distanceMeters,
    this.etaMinutes,
  });

  factory DriverLocation.fromJson(Map<String, dynamic> json) {
    return DriverLocation(
      driverId: json['driver_id'] ?? 0,
      driverName: json['driver_name'] ?? '',
      latitude: (json['latitude'] ?? 0.0).toDouble(),
      longitude: (json['longitude'] ?? 0.0).toDouble(),
      speed: json['speed'] != null ? (json['speed'] as num).toDouble() : null,
      status: json['status'] ?? 'offline',
      lastUpdated: DateTime.parse(json['last_updated'] ?? DateTime.now().toIso8601String()),
      distanceMeters: json['distance_meters'],
      etaMinutes: json['eta_minutes'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'driver_id': driverId,
      'driver_name': driverName,
      'latitude': latitude,
      'longitude': longitude,
      'speed': speed,
      'status': status,
      'last_updated': lastUpdated.toIso8601String(),
      'distance_meters': distanceMeters,
      'eta_minutes': etaMinutes,
    };
  }

  DriverLocation copyWith({
    int? driverId,
    String? driverName,
    double? latitude,
    double? longitude,
    double? speed,
    String? status,
    DateTime? lastUpdated,
    int? distanceMeters,
    int? etaMinutes,
  }) {
    return DriverLocation(
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      speed: speed ?? this.speed,
      status: status ?? this.status,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      etaMinutes: etaMinutes ?? this.etaMinutes,
    );
  }
}
