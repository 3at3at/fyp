import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/app_locale.dart';

class DriverSettingsScreen extends StatefulWidget {
  const DriverSettingsScreen({super.key});

  @override
  State<DriverSettingsScreen> createState() => _DriverSettingsScreenState();
}

class _DriverSettingsScreenState extends State<DriverSettingsScreen> {
  bool _arabic = false;

  @override
  void initState() {
    super.initState();
    _loadLocale();
  }

  Future<void> _loadLocale() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _arabic = (prefs.getString('app_locale') ?? 'en') == 'ar';
    });
  }

  Future<void> _setLocale(bool ar) async {
    final code = ar ? 'ar' : 'en';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_locale', code);
    setState(() => _arabic = ar);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ar ? 'تم تغيير اللغة إلى العربية' : 'Language switched to English'),
        duration: const Duration(seconds: 2),
      ),
    );
    // Update in-memory and navigate to Driver Home
    await AppLocale.setLocale(code);
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2C3E50),
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF8F9FA),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2C3E50).withOpacity(0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.language, color: Color(0xFF3498DB)),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Language (اللغة)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2C3E50),
                  ),
                ),
              ),
              Switch(
                value: _arabic,
                onChanged: (v) => _setLocale(v),
                activeColor: const Color(0xFF27AE60),
              )
            ],
          ),
        ),
      ),
    );
  }
}


