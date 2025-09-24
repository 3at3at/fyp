import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/api_constants.dart';

class AuthRepository {
  final String _baseUrl = "${ApiConstants.baseUrl}/auth";

  Future<void> login(String phone, String password) async {
    const int maxRetries = 3;
    const Duration requestTimeout = Duration(seconds: 15);

    final http.Client client = http.Client();
    try {
      // Quick reachability ping to avoid long hangs
      try {
        final uri = Uri.parse(ApiConstants.baseUrl);
        final ping = await client.get(uri).timeout(const Duration(seconds: 3));
        if (ping.statusCode <= 0) {
          throw Exception('Server unreachable');
        }
      } catch (_) {
        throw Exception(
          'Server unreachable. Make sure phone and server are on the same network.',
        );
      }

      for (int attempt = 1; attempt <= maxRetries; attempt++) {
        try {
          final uri = Uri.parse('$_baseUrl/driver/login');
          // Debug log: where are we posting to
          // ignore: avoid_print
          print(
            '🚗 Driver: POST ' +
                uri.toString() +
                ' (attempt ' +
                attempt.toString() +
                '/' +
                maxRetries.toString() +
                ')',
          );
          final response = await client
              .post(
                uri,
                headers: <String, String>{
                  'Content-Type': 'application/json; charset=UTF-8',
                  'Accept': 'application/json',
                },
                body: jsonEncode(<String, String>{
                  'phone': phone.trim(),
                  'password': password,
                }),
              )
              .timeout(requestTimeout);

          if (response.statusCode == 401) {
            throw Exception('Invalid credentials');
          } else if (response.statusCode != 200 && response.statusCode != 201) {
            throw Exception('Server error (${response.statusCode})');
          }

          final Map<String, dynamic> responseBody = jsonDecode(response.body);

          if (responseBody['status'] == true) {
            final String token = responseBody['token'];
            final user = responseBody['user'];

            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('auth_token', token);
            // DEBUG: remove this print before release
            // ignore: avoid_print
            print('DEBUG driver token: ' + token);

            // Store driver information
            if (user != null) {
              await prefs.setString('driver_id', user['id'].toString());
              await prefs.setString('driver_name', user['name'] ?? 'Driver');
              await prefs.setString('driver_phone', user['phone'] ?? '');
              await prefs.setString('driver_email', user['email'] ?? '');
            }

            return;
          } else {
            final String message = responseBody['message'] ?? 'Failed to login';
            throw Exception(message);
          }
        } on TimeoutException {
          if (attempt == maxRetries) {
            throw Exception('Request timeout. Please try again.');
          }
        } on SocketException {
          if (attempt == maxRetries) {
            throw Exception(
              'Connection error. Check your internet connection.',
            );
          }
        } catch (e) {
          if (attempt == maxRetries) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
          }
        }

        // Exponential backoff (1s, 2s, ...)
        await Future.delayed(Duration(seconds: attempt));
      }
    } finally {
      client.close();
    }
  }

  Future<void> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token != null) {
        // Call backend logout endpoint
        final response = await http
            .post(
              Uri.parse('$_baseUrl/logout'),
              headers: <String, String>{
                'Content-Type': 'application/json; charset=UTF-8',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
              },
            )
            .timeout(const Duration(seconds: 30));

        // Even if backend call fails, we still want to clear local token
        print('Logout response: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('Logout error: $e');
      // Continue with local logout even if backend call fails
    } finally {
      // Always clear local token and user data
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('driver_id');
      await prefs.remove('driver_name');
      await prefs.remove('driver_phone');
      await prefs.remove('driver_email');
    }
  }
}
