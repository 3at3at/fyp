class ApiConstants {
  // Base URL for the backend API
  static const String baseUrl = 'http://192.168.10.52:8000/api';

  // Alternative URLs for different environments
  static const String localhostUrl = 'http://localhost:8000/api';
  static const String emulatorUrl = 'http://10.0.2.2:8000/api';

  // API endpoints
  static const String authEndpoint = '/auth';
  static const String customerEndpoint = '/customer';
  static const String driverEndpoint = '/driver';
  static const String ridesEndpoint = '/rides';
  static const String gpsEndpoint = '/gps';
  static const String chatEndpoint = '/chat';

  // Full endpoint URLs
  static String get authUrl => '$baseUrl$authEndpoint';
  static String get customerUrl => '$baseUrl$customerEndpoint';
  static String get driverUrl => '$baseUrl$driverEndpoint';
  static String get ridesUrl => '$baseUrl$ridesEndpoint';
  static String get gpsUrl => '$baseUrl$gpsEndpoint';
  static String get chatUrl => '$baseUrl$chatEndpoint';

  // Specific endpoint methods
  static String get driverLoginUrl => '$authUrl/driver/login';
  static String get driverRegisterUrl => '$authUrl/driver/register';
  static String get driverRidesUrl => '$driverUrl/rides';
  static String get driverRideRequestsUrl => '$driverUrl/ride-requests';
  static String get driverRideHistoryUrl => '$driverUrl/ride-history';
  static String get driverStatsUrl => '$driverUrl/stats';
  static String get driverProfileUrl => '$driverUrl/profile';
  static String get driverAvatarUrl => '$driverUrl/profile/avatar';
  static String get gpsUpdateLocationUrl => '$gpsUrl/update-location';
  static String get gpsDriverLocationUrl => '$gpsUrl/driver-location';
  static String get chatMessagesUrl => '$chatUrl/messages';

  // Chat helper methods
  static String chatMessagesForRide(String rideId) =>
      '$chatUrl/messages/$rideId';
  static String get chatSendUrl => '$chatUrl/send';
  static String chatMarkReadUrl(String rideId) => '$chatUrl/mark-read/$rideId';
  static String get chatClearAllUrl => '$chatUrl/clear-all';

  // Helper method to build ride-specific URLs
  static String getRideUrl(String rideId) => '$ridesUrl/$rideId';
  static String getDriverLocationUrl(String driverId) =>
      '$gpsUrl/driver-location/$driverId';
  static String getRideETAUri(String rideId) => '$gpsUrl/ride-eta/$rideId';
}
