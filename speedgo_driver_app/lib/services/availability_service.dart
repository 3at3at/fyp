import 'package:shared_preferences/shared_preferences.dart';

class AvailabilityService {
  static const String _key = 'driver_available';

  static Future<bool> isAvailable() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? true;
  }

  static Future<void> setAvailable(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}


