import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/api_constants.dart';
import '../../services/availability_service.dart';
import '../../l10n/app_localizations.dart';

class DriverProfileScreen extends StatefulWidget {
  const DriverProfileScreen({super.key});

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  bool _available = true;
  String _name = 'Driver';
  int? _id;
  String? _avatarUrl;
  bool _loading = true;
  List<Map<String, dynamic>> _todayOrders = [];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final token = prefs.getString('auth_token');
      final resp = await http
          .get(
            Uri.parse(ApiConstants.driverProfileUrl),
            headers: {
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final dynamic idRaw =
            data['id'] ??
            data['driver_id'] ??
            data['user_id'] ??
            (data['driver'] is Map ? data['driver']['id'] : null) ??
            (data['user'] is Map ? data['user']['id'] : null);
        final int? parsedId =
            idRaw is int ? idRaw as int : int.tryParse(idRaw?.toString() ?? '');
        setState(() {
          _name =
              (data['name'] ?? prefs.getString('driver_name') ?? 'Driver')
                  .toString();
          _id = parsedId;
          _avatarUrl = data['avatar']?.toString();
        });
        if (_id == null && token != null) {
          // Fallback: fetch from /user
          try {
            final u = await http
                .get(
                  Uri.parse('${ApiConstants.baseUrl}/user'),
                  headers: {
                    'Accept': 'application/json',
                    'Authorization': 'Bearer $token',
                  },
                )
                .timeout(const Duration(seconds: 8));
            if (u.statusCode == 200) {
              final ud = jsonDecode(u.body);
              final dynamic uidRaw = ud['id'] ?? ud['user_id'];
              final int? uid =
                  uidRaw is int
                      ? uidRaw as int
                      : int.tryParse(uidRaw?.toString() ?? '');
              if (uid != null && mounted) setState(() => _id = uid);
            }
          } catch (_) {}
        }
      } else {
        setState(() {
          _name = prefs.getString('driver_name') ?? 'Driver';
        });
      }
    } catch (_) {
      setState(() {
        _name = prefs.getString('driver_name') ?? 'Driver';
      });
    }

    _available = await AvailabilityService.isAvailable();
    await _loadTodayOrders();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadTodayOrders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) return;
      final response = await http
          .get(
            Uri.parse(ApiConstants.driverRideHistoryUrl),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final rides = (data['rides'] ?? data['data'] ?? []) as List? ?? [];
        final nowLocal = DateTime.now();
        _todayOrders =
            rides
                .whereType<Map>()
                .where((e) {
                  final status = (e['status'] ?? '').toString().toLowerCase();
                  if (status != 'completed') return false;
                  final createdRaw = e['created_at']?.toString();
                  if (createdRaw == null || createdRaw.isEmpty) return false;
                  DateTime? created;
                  try {
                    created = DateTime.parse(createdRaw);
                  } catch (_) {}
                  if (created == null) return false;
                  final local = created.toLocal();
                  return local.year == nowLocal.year &&
                      local.month == nowLocal.month &&
                      local.day == nowLocal.day;
                })
                .map(
                  (e) => {
                    'pickup': (e['pickup_location'] ?? '').toString(),
                    'dropoff': (e['dropoff_location'] ?? '').toString(),
                  },
                )
                .toList()
                .cast<Map<String, dynamic>>();
      }
    } catch (_) {}
  }

  Future<void> _toggleAvailability(bool value) async {
    await AvailabilityService.setAvailable(value);
    if (mounted) setState(() => _available = value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).t('driver_profile')),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2C3E50),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.settings,
              color: Color(0xFF3498DB),
              size: 20,
            ),
            onPressed: () => Navigator.pushNamed(context, '/driver_settings'),
          ),
        ],
      ),
      backgroundColor: const Color(0xFFF8F9FA),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderCard(),
          const SizedBox(height: 16),
          _buildAvailabilityCard(),
          const SizedBox(height: 16),
          _buildTodayOrdersCard(),
        ],
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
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
          CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xFF3498DB).withOpacity(0.1),
            backgroundImage:
                _avatarUrl != null ? NetworkImage(_avatarUrl!) : null,
            child:
                _avatarUrl == null
                    ? const Icon(Icons.person, color: Color(0xFF3498DB))
                    : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2C3E50),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'ID: ${_id?.toString() ?? '-'}',
                  style: const TextStyle(color: Color(0xFF7F8C8D)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailabilityCard() {
    return Container(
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF27AE60).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_tethering,
              color: Color(0xFF27AE60),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              AppLocalizations.of(context).t('online_availability'),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2C3E50),
              ),
            ),
          ),
          Switch(
            value: _available,
            onChanged: (v) => _toggleAvailability(v),
            activeColor: const Color(0xFF27AE60),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayOrdersCard() {
    final Color primary = const Color(0xFF3498DB);
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.motorcycle, color: primary, size: 18),
              ),
              const SizedBox(width: 12),
              Text(
                AppLocalizations.of(context).t('todays_deliveries'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2C3E50),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_todayOrders.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF6FAFF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE6EEF8)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.inbox_outlined, color: Color(0xFF7F8C8D)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No deliveries today',
                      style: TextStyle(color: Color(0xFF7F8C8D)),
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                final order = _todayOrders[index];
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFDFEFF), Color(0xFFF7FBFF)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2C3E50).withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(color: const Color(0xFFEAF1FA)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 64,
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(14),
                            bottomLeft: Radius.circular(14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.place,
                                    size: 16,
                                    color: Color(0xFF7F8C8D),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      order['pickup'] ?? 'Unknown',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF2C3E50),
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.flag,
                                    size: 16,
                                    color: Color(0xFF7F8C8D),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      order['dropoff'] ?? 'Unknown',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF2C3E50),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                );
              },
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemCount: _todayOrders.length,
            ),
        ],
      ),
    );
  }
}
