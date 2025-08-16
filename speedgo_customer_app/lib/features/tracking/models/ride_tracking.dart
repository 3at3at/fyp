import 'driver_location.dart';

class RideTracking {
  final int rideId;
  final int? etaMinutes;
  final int? distanceMeters;
  final DriverLocation? driverLocation;
  final MapLocation pickupLocation;

  RideTracking({
    required this.rideId,
    this.etaMinutes,
    this.distanceMeters,
    this.driverLocation,
    required this.pickupLocation,
  });

  factory RideTracking.fromJson(Map<String, dynamic> json) {
    return RideTracking(
      rideId: json['ride_id'] ?? 0,
      etaMinutes: json['eta_minutes'],
      distanceMeters: json['distance_meters'],
      driverLocation: json['driver_location'] != null 
          ? DriverLocation.fromJson(json['driver_location']) 
          : null,
      pickupLocation: MapLocation.fromJson(json['pickup_location'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ride_id': rideId,
      'eta_minutes': etaMinutes,
      'distance_meters': distanceMeters,
      'driver_location': driverLocation?.toJson(),
      'pickup_location': pickupLocation.toJson(),
    };
  }

  RideTracking copyWith({
    int? rideId,
    int? etaMinutes,
    int? distanceMeters,
    DriverLocation? driverLocation,
    MapLocation? pickupLocation,
  }) {
    return RideTracking(
      rideId: rideId ?? this.rideId,
      etaMinutes: etaMinutes ?? this.etaMinutes,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      driverLocation: driverLocation ?? this.driverLocation,
      pickupLocation: pickupLocation ?? this.pickupLocation,
    );
  }
}

class MapLocation {
  final double latitude;
  final double longitude;

  MapLocation({
    required this.latitude,
    required this.longitude,
  });

  factory MapLocation.fromJson(Map<String, dynamic> json) {
    return MapLocation(
      latitude: (json['latitude'] ?? 0.0).toDouble(),
      longitude: (json['longitude'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}
