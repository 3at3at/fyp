import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/api_constants.dart';

class AuthRepository {
  final String _baseUrl = ApiConstants.authUrl;

  Future<void> login(String phone, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/customer/login'),
            headers: <String, String>{
              'Content-Type': 'application/json; charset=UTF-8',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, String>{
              'phone': phone.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 401) {
        throw Exception('Invalid credentials');
      } else if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Server error (${response.statusCode})');
      }

      final responseBody = jsonDecode(response.body);

      if (responseBody['status'] == true) {
        final token = responseBody['token'];
        final user = responseBody['user'];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);

        // Store user information
        if (user != null) {
          await prefs.setString('user_id', user['id'].toString());
          await prefs.setString('user_name', user['name'] ?? 'Customer');
          await prefs.setString('customer_id', user['id'].toString());
          await prefs.setString('user_phone', user['phone'] ?? '');
          await prefs.setString('user_email', user['email'] ?? '');
        }

        print(
          'Customer login successful - ID: ${user?['id']}, Name: ${user?['name']}',
        );
      } else {
        throw Exception(responseBody['message'] ?? 'Failed to login');
      }
    } on TimeoutException {
      throw Exception(
        'Request timeout. Please check your internet and try again.',
      );
    } on SocketException {
      throw Exception(
        'Connection error. Make sure you are on the same network as the server.',
      );
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_id');
    await prefs.remove('user_name');
    await prefs.remove('customer_id');
    await prefs.remove('user_phone');
    await prefs.remove('user_email');
  }

  Future<void> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/register'),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
        'Accept': 'application/json',
      },
      body: jsonEncode(<String, String>{
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
      }),
    );

    final responseBody = jsonDecode(response.body);

    if (responseBody['status'] == true) {
      // Success
    } else {
      throw Exception(responseBody['message'] ?? 'Failed to register');
    }
  }

  Future<void> verifyOtp({required String phone, required String otp}) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/verify-otp'),
            headers: <String, String>{
              'Content-Type': 'application/json; charset=UTF-8',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, String>{
              'phone': phone.trim(),
              'otp': otp.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Server error (${response.statusCode})');
      }

      final responseBody = jsonDecode(response.body);

      if (responseBody['status'] == true) {
        final token = responseBody['token'];
        final user = responseBody['user'];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);

        // Store user information
        if (user != null) {
          await prefs.setString('user_id', user['id'].toString());
          await prefs.setString('user_name', user['name'] ?? 'Customer');
          await prefs.setString('customer_id', user['id'].toString());
          await prefs.setString('user_phone', user['phone'] ?? '');
          await prefs.setString('user_email', user['email'] ?? '');
        }
      } else {
        throw Exception(responseBody['message'] ?? 'Failed to verify OTP');
      }
    } on TimeoutException {
      throw Exception('Request timeout. Please try again.');
    } on SocketException {
      throw Exception('Connection error. Check your internet connection.');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return token != null && token.isNotEmpty;
  }
}
