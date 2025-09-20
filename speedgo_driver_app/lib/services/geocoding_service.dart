import 'dart:convert';
import 'package:http/http.dart' as http;

class GeocodingService {
  static const String _apiKey = "AIzaSyDUAPMhKz0uqqwkVoWTdwpb0U9QSlpYHqE";

  /// Converts coordinates to a readable address using Google Geocoding API
  static Future<String> getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    try {
      print('🗺️ Reverse geocoding: $latitude, $longitude');

      final url =
          'https://maps.googleapis.com/maps/api/geocode/json'
          '?latlng=$latitude,$longitude'
          '&key=$_apiKey'
          '&language=en'
          '&region=LB'; // Lebanon region

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'OK' && data['results'].isNotEmpty) {
          // Get the first result's formatted address
          final formattedAddress =
              data['results'][0]['formatted_address'] as String;

          print('🗺️ Reverse geocoding success: $formattedAddress');

          // Clean up the address by removing unnecessary parts
          String cleanAddress = formattedAddress;

          // Remove "Unnamed Road" if it exists
          cleanAddress = cleanAddress.replaceAll('Unnamed Road, ', '');

          // If address is too long, try to get a shorter version
          if (cleanAddress.length > 60) {
            // Try to find the most relevant parts (locality, area, country)
            final addressComponents =
                data['results'][0]['address_components'] as List;

            String? locality;
            String? area;
            String? country;

            for (var component in addressComponents) {
              final types = List<String>.from(component['types']);

              if (types.contains('locality')) {
                locality = component['long_name'];
              } else if (types.contains('sublocality') ||
                  types.contains('neighborhood')) {
                area = component['long_name'];
              } else if (types.contains('country')) {
                country = component['long_name'];
              }
            }

            // Build a shorter, more readable address
            List<String> parts = [];
            if (area != null) parts.add(area);
            if (locality != null && locality != area) parts.add(locality);
            if (country != null && country == 'Lebanon') {
              // For Lebanon, add it only if no other parts
              if (parts.isEmpty) parts.add(country);
            } else if (country != null) {
              parts.add(country);
            }

            if (parts.isNotEmpty) {
              cleanAddress = parts.join(', ');
            }
          }

          return cleanAddress;
        } else {
          print('❌ Geocoding API error: ${data['status']}');
          return _fallbackAddress(latitude, longitude);
        }
      } else {
        print('❌ Geocoding HTTP error: ${response.statusCode}');
        return _fallbackAddress(latitude, longitude);
      }
    } catch (e) {
      print('❌ Geocoding exception: $e');
      return _fallbackAddress(latitude, longitude);
    }
  }

  /// Validates if a location string looks like a plus code
  static bool isPlusCode(String location) {
    // Plus codes typically look like: RGJ7+W22, RGJ7+W22
    final plusCodePattern = RegExp(r'^[A-Z0-9]{4}\+[A-Z0-9]{2,}');
    return plusCodePattern.hasMatch(location);
  }

  /// Validates if a location string looks like coordinates
  static bool isCoordinateString(String location) {
    // Check if it's just numbers and commas/periods
    final coordPattern = RegExp(r'^-?\d+\.?\d*,\s*-?\d+\.?\d*$');
    return coordPattern.hasMatch(location.trim());
  }

  /// Cleans up location display by converting plus codes and coordinates
  static Future<String> cleanupLocationDisplay(
    String location, {
    double? latitude,
    double? longitude,
  }) async {
    if (location.isEmpty) {
      return 'Unknown Location';
    }

    // If it's a plus code or looks like coordinates, try to reverse geocode
    if (isPlusCode(location) || isCoordinateString(location)) {
      if (latitude != null && longitude != null) {
        return await getAddressFromCoordinates(latitude, longitude);
      }
    }

    // Clean up common issues with existing addresses
    String cleanLocation = location;

    // Remove duplicate text (like "RGJ7+W22, RGJ7+W22")
    final parts = cleanLocation.split(', ');
    final uniqueParts = parts.toSet().toList();
    if (uniqueParts.length < parts.length) {
      cleanLocation = uniqueParts.join(', ');
    }

    // If it's still a plus code after cleanup, use fallback
    if (isPlusCode(cleanLocation)) {
      if (latitude != null && longitude != null) {
        return await getAddressFromCoordinates(latitude, longitude);
      } else {
        return _fallbackAddress(null, null);
      }
    }

    return cleanLocation;
  }

  /// Fallback address when geocoding fails
  static String _fallbackAddress(double? latitude, double? longitude) {
    if (latitude != null && longitude != null) {
      return 'Location ($latitude, $longitude)';
    }
    return 'Unknown Location';
  }

  /// Get coordinates from a location string if it contains them
  static Map<String, double>? extractCoordinates(String location) {
    try {
      if (isCoordinateString(location)) {
        final parts = location.split(',');
        if (parts.length == 2) {
          final lat = double.tryParse(parts[0].trim());
          final lng = double.tryParse(parts[1].trim());
          if (lat != null && lng != null) {
            return {'latitude': lat, 'longitude': lng};
          }
        }
      }
    } catch (e) {
      print('Error extracting coordinates: $e');
    }
    return null;
  }
}
