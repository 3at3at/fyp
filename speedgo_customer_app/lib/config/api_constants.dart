class ApiConstants {
  static const String baseUrl = 'http://192.168.10.52:8000/api';

  // roots
  static const String authEndpoint = '/auth';
  static const String customerEndpoint = '/customer';
  static const String driverEndpoint = '/driver';
  static const String ridesEndpoint = '/rides';
  static const String gpsEndpoint = '/gps';
  static const String chatEndpoint = '/chat';

  // group roots
  static String get authUrl => '$baseUrl$authEndpoint';
  static String get customerUrl => '$baseUrl$customerEndpoint';
  static String get driverUrl => '$baseUrl$driverEndpoint';
  static String get ridesUrl => '$baseUrl$ridesEndpoint';
  static String get gpsUrl => '$baseUrl$gpsEndpoint';
  static String get chatUrl => '$baseUrl$chatEndpoint';

  // auth
  static String get customerLoginUrl => '$authUrl/customer/login';
  static String get driverLoginUrl => '$authUrl/driver/login';
  static String get forgotPasswordUrl => '$authUrl/password/forgot';
  static String get resetPasswordUrl => '$authUrl/password/reset';
  static String get forgotPasswordByPhoneUrl =>
      '$authUrl/password/forgot-by-phone';
  static String get verifyResetCodeUrl => '$authUrl/password/verify-code';

  // customer
  static String get customerProfileUrl => '$customerUrl';
  static String get customerActiveRidesUrl => '$customerUrl/active-rides';
  // your route list shows '/api/rides' for history (not '/customer/rides')
  static String get customerRidesUrl => '$baseUrl/rides';
  static String get customerChangePasswordUrl => '$customerUrl/change-password';
  static String get customerDeleteUrl => '$customerUrl/delete';
  static String get customerAvatarUploadUrl => '$customerUrl/avatar';

  // driver
  static String get driverRidesUrl => '$driverUrl/rides';
  static String get driverRideRequestsUrl => '$driverUrl/ride-requests';

  // rides
  static String get rideBookUrl => '$ridesUrl/book';
  static String get rideCancelUrl => '$ridesUrl/cancel';
  static String get rideEstimateFareUrl => '$ridesUrl/estimate-fare';
  static String getRideUrl(String rideId) => '$ridesUrl/$rideId';

  // GPS (IDs are required on two endpoints)
  static String get gpsUpdateLocationUrl => '$gpsUrl/update-location';
  static String getDriverLocationUrl(String driverId) =>
      '$gpsUrl/driver-location/$driverId';
  static String getRideETAUrl(String rideId) => '$gpsUrl/ride-eta/$rideId';

  // Chat (IDs required)
  static String chatMessagesForRide(String rideId) =>
      '$chatUrl/messages/$rideId';
  static String get chatSendUrl => '$chatUrl/send';
  static String chatMarkReadUrl(String rideId) => '$chatUrl/mark-read/$rideId';
  static String get chatClearAllUrl => '$chatUrl/clear-all';
}
