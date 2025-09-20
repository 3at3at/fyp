import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:permission_handler/permission_handler.dart';
import '../../../config/api_constants.dart';

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  bool _loadingSettings = true;
  bool _rideNotifs = true;
  bool _chatNotifs = true;
  bool _marketingNotifs = false;

  @override
  void initState() {
    super.initState();
    _loadNotificationSettings();
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not open link')));
      }
    } catch (_) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not open link')));
    }
  }

  Future<void> _clearCachedProfile(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_name');
      await prefs.remove('user_phone');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cached profile cleared'),
          backgroundColor: Color(0xFF27AE60),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to clear cache: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Privacy & Security',
          style: Theme.of(context).appBarTheme.titleTextStyle,
        ),
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).appBarTheme.foregroundColor,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Notifications toggles
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Ride notifications'),
                  subtitle: const Text('Driver status and ride updates'),
                  trailing: Switch(
                    value: _rideNotifs,
                    onChanged:
                        _loadingSettings ? null : (v) => _updateNotifs(ride: v),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Chat notifications'),
                  subtitle: const Text('Messages from drivers'),
                  trailing: Switch(
                    value: _chatNotifs,
                    onChanged:
                        _loadingSettings ? null : (v) => _updateNotifs(chat: v),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Marketing notifications'),
                  subtitle: const Text('Promotions and tips'),
                  trailing: Switch(
                    value: _marketingNotifs,
                    onChanged:
                        _loadingSettings
                            ? null
                            : (v) => _updateNotifs(marketing: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Location permission shortcut
          _tile(
            context,
            icon: Icons.location_on,
            title: 'Location permission',
            subtitle: 'Required for pickup, ETA and live tracking',
            onTap: () => openAppSettings(),
          ),
          const SizedBox(height: 12),
          // Logout all devices
          _tile(
            context,
            icon: Icons.logout,
            title: 'Log out from all devices',
            subtitle: 'Revoke access on all your sessions',
            onTap: _logoutAllDevices,
          ),
          const SizedBox(height: 12),
          _tile(
            context,
            icon: Icons.privacy_tip,
            title: 'Privacy Policy',
            subtitle: 'Read how we handle your data',
            onTap: () => _openUrl(context, 'https://yourdomain.com/privacy'),
          ),
          const SizedBox(height: 8),
          _tile(
            context,
            icon: Icons.description,
            title: 'Terms of Service',
            subtitle: 'Read the terms for using the app',
            onTap: () => _openUrl(context, 'https://yourdomain.com/terms'),
          ),
          const SizedBox(height: 8),
          _tile(
            context,
            icon: Icons.cleaning_services,
            title: 'Clear cached profile',
            subtitle: 'Remove locally cached name & phone',
            onTap: () => _clearCachedProfile(context),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF3498DB).withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: const Color(0xFF3498DB), size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).textTheme.titleMedium?.color,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: Theme.of(context).textTheme.bodyMedium?.color,
          fontSize: 14,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        color: Theme.of(context).textTheme.bodyMedium?.color,
        size: 16,
      ),
      onTap: onTap,
    );
  }

  Future<void> _loadNotificationSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) {
        setState(() => _loadingSettings = false);
        return;
      }
      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/notifications/settings'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map;
        setState(() {
          _rideNotifs = (data['ride_notifications'] ?? true) == true;
          _chatNotifs = (data['chat_notifications'] ?? true) == true;
          _marketingNotifs = (data['marketing_notifications'] ?? false) == true;
          _loadingSettings = false;
        });
      } else {
        setState(() => _loadingSettings = false);
      }
    } catch (_) {
      setState(() => _loadingSettings = false);
    }
  }

  Future<void> _updateNotifs({bool? ride, bool? chat, bool? marketing}) async {
    setState(() {
      if (ride != null) _rideNotifs = ride;
      if (chat != null) _chatNotifs = chat;
      if (marketing != null) _marketingNotifs = marketing;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) return;
      await http.put(
        Uri.parse('${ApiConstants.baseUrl}/notifications/settings'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'ride_notifications': _rideNotifs,
          'chat_notifications': _chatNotifs,
          'marketing_notifications': _marketingNotifs,
        }),
      );
    } catch (_) {}
  }

  Future<void> _logoutAllDevices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) return;
      final res = await http.post(
        Uri.parse('${ApiConstants.authUrl}/logout-all'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Logged out from all devices'),
            backgroundColor: Color(0xFF27AE60),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to logout from all devices'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }
}
