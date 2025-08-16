import 'driver_location.dart';

class ActiveRide {
  final int rideId;
  final int driverId;
  final String driverName;
  final String driverPhone;
  final String pickupLocation;
  final String dropoffLocation;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? destinationLatitude;
  final double? destinationLongitude;
  final String status;
  final DriverLocation? driverLocation;
  final DateTime createdAt;

  ActiveRide({
    required this.rideId,
    required this.driverId,
    required this.driverName,
    required this.driverPhone,
    required this.pickupLocation,
    required this.dropoffLocation,
    this.pickupLatitude,
    this.pickupLongitude,
    this.destinationLatitude,
    this.destinationLongitude,
    required this.status,
    this.driverLocation,
    required this.createdAt,
  });

  factory ActiveRide.fromJson(Map<String, dynamic> json) {
    return ActiveRide(
      rideId: json['ride_id'] ?? 0,
      driverId: json['driver_id'] ?? 0,
      driverName: json['driver_name'] ?? '',
      driverPhone: json['driver_phone'] ?? '',
      pickupLocation: json['pickup_location'] ?? '',
      dropoffLocation: json['dropoff_location'] ?? '',
      pickupLatitude: json['pickup_latitude']?.toDouble(),
      pickupLongitude: json['pickup_longitude']?.toDouble(),
      destinationLatitude: json['destination_latitude']?.toDouble(),
      destinationLongitude: json['destination_longitude']?.toDouble(),
      status: json['status'] ?? 'pending',
      driverLocation: json['driver_location'] != null 
          ? DriverLocation.fromJson(json['driver_location']) 
          : null,
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ride_id': rideId,
      'driver_id': driverId,
      'driver_name': driverName,
      'driver_phone': driverPhone,
      'pickup_location': pickupLocation,
      'dropoff_location': dropoffLocation,
      'pickup_latitude': pickupLatitude,
      'pickup_longitude': pickupLongitude,
      'destination_latitude': destinationLatitude,
      'destination_longitude': destinationLongitude,
      'status': status,
      'driver_location': driverLocation?.toJson(),
      'created_at': createdAt.toIso8601String(),
    };
  }
}
