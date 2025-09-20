import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../services/ai_route_service.dart';

class AIRouteSelector extends StatefulWidget {
  final LatLng pickup;
  final LatLng dropoff;
  final Function(Map<String, dynamic>) onRouteSelected;
  final RoutePreference initialPreference;
  final Function(List<Map<String, dynamic>>)? onRoutesLoaded;

  const AIRouteSelector({
    super.key,
    required this.pickup,
    required this.dropoff,
    required this.onRouteSelected,
    this.initialPreference = RoutePreference.balanced,
    this.onRoutesLoaded,
  });

  @override
  State<AIRouteSelector> createState() => _AIRouteSelectorState();
}

class _AIRouteSelectorState extends State<AIRouteSelector> {
  Map<String, dynamic>? _routeData;
  bool _isLoading = true;
  RoutePreference _selectedPreference = RoutePreference.balanced;
  int _selectedRouteIndex = 0;

  @override
  void initState() {
    super.initState();
    _selectedPreference = widget.initialPreference;
    _optimizeRoutes();
  }

  @override
  void didUpdateWidget(AIRouteSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Check if pickup or dropoff locations have changed
    if (oldWidget.pickup != widget.pickup ||
        oldWidget.dropoff != widget.dropoff) {
      print('🗺️ Pickup or dropoff location changed, refreshing routes');
      print(
        '   Old pickup: ${oldWidget.pickup.latitude}, ${oldWidget.pickup.longitude}',
      );
      print(
        '   New pickup: ${widget.pickup.latitude}, ${widget.pickup.longitude}',
      );
      print(
        '   Old dropoff: ${oldWidget.dropoff.latitude}, ${oldWidget.dropoff.longitude}',
      );
      print(
        '   New dropoff: ${widget.dropoff.latitude}, ${widget.dropoff.longitude}',
      );

      // Reset selected route index and refresh routes
      _selectedRouteIndex = 0;
      _optimizeRoutes();
    }
  }

  Future<void> _optimizeRoutes() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final routeData = await AIRouteService.getOptimizedRoutes(
        pickup: widget.pickup,
        dropoff: widget.dropoff,
        preference: _selectedPreference,
      );

      setState(() {
        _routeData = routeData;
        _isLoading = false;
        // Keep the same route index if possible, otherwise default to 0
        if (_selectedRouteIndex >= routeData['routes'].length) {
          _selectedRouteIndex = 0;
        }
      });

      // Notify parent when routes are loaded
      final routes = routeData['routes'] as List<Map<String, dynamic>>;
      print('📊 Loaded ${routes.length} routes:');
      for (int i = 0; i < routes.length; i++) {
        print(
          '  Route ${i + 1}: ${routes[i]['route_id']} - ${routes[i]['distance'].toStringAsFixed(1)}km, ${routes[i]['duration'].toStringAsFixed(0)}min',
        );
      }
      widget.onRoutesLoaded?.call(routes);
    } catch (e) {
      print('❌ Error optimizing routes: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoadingCard();
    }

    if (_routeData == null) {
      return _buildErrorCard();
    }

    return _buildRouteSelector();
  }

  Widget _buildLoadingCard() {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(
              '🤖 AI is finding the best routes...',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 24),
            const SizedBox(height: 8),
            Text(
              'Unable to optimize routes',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _optimizeRoutes,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteSelector() {
    final routes = _routeData!['routes'] as List<Map<String, dynamic>>;

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(Icons.route, color: Colors.blue, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'AI Route Optimization',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${routes.length} routes found',
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Preference selector
            _buildPreferenceSelector(),
            const SizedBox(height: 16),

            // Route options
            _buildRouteOptions(routes),
            const SizedBox(height: 16),

            // Selected route details
            _buildSelectedRouteDetails(routes[_selectedRouteIndex]),
            const SizedBox(height: 16),

            // Action buttons
            _buildActionButtons(routes[_selectedRouteIndex]),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferenceSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Route Preference',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children:
              RoutePreference.values.map((preference) {
                final isSelected = _selectedPreference == preference;
                return ChoiceChip(
                  label: Text(_getPreferenceLabel(preference)),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      print(
                        '🔄 Changing preference to: ${_getPreferenceLabel(preference)}',
                      );
                      setState(() {
                        _selectedPreference = preference;
                      });
                      _optimizeRoutes();
                    }
                  },
                  selectedColor: Colors.blue[100],
                  checkmarkColor: Colors.blue,
                );
              }).toList(),
        ),
      ],
    );
  }

  Widget _buildRouteOptions(List<Map<String, dynamic>> routes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Route Options',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 12),
            itemCount: routes.length,
            itemBuilder: (context, index) {
              final route = routes[index];
              final isSelected = index == _selectedRouteIndex;
              final isRecommended = index == 0;

              return Container(
                width: 200,
                margin: const EdgeInsets.only(right: 12),
                child: Card(
                  color: isSelected ? Colors.blue[50] : null,
                  shape:
                      isSelected
                          ? RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(
                              color: Colors.blue,
                              width: 2,
                            ),
                          )
                          : RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                  child: InkWell(
                    onTap: () {
                      print(
                        '🔄 Tapping route ${index + 1} (route_id: ${routes[index]['route_id']})',
                      );
                      setState(() {
                        _selectedRouteIndex = index;
                      });
                      // Notify parent of route selection
                      widget.onRouteSelected(routes[index]);
                      print(
                        '✅ Route ${index + 1} selected, index: $_selectedRouteIndex',
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Route ${index + 1}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (isRecommended)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green[100],
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Best',
                                    style: TextStyle(
                                      color: Colors.green[700],
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildRouteInfo(route),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRouteInfo(Map<String, dynamic> route) {
    final distance = (route['distance'] as num?)?.toDouble() ?? 0.0;
    final duration = (route['duration'] as num?)?.toDouble() ?? 0.0;
    final trafficLevel = (route['traffic_level'] as num?)?.toDouble() ?? 0.0;
    final hasTolls = route['toll_roads'] as bool? ?? false;
    final analysis = route['analysis'] as Map<String, dynamic>? ?? {};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${distance.toStringAsFixed(1)} km • ${duration.toStringAsFixed(0)} min',
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              _getTrafficIcon(trafficLevel),
              size: 12,
              color: _getTrafficColor(trafficLevel),
            ),
            const SizedBox(width: 4),
            Text(
              _getTrafficText(trafficLevel),
              style: TextStyle(
                fontSize: 10,
                color: _getTrafficColor(trafficLevel),
              ),
            ),
            if (hasTolls) ...[
              const SizedBox(width: 8),
              const Icon(Icons.attach_money, size: 12, color: Colors.orange),
              const Text(
                'Tolls',
                style: TextStyle(fontSize: 10, color: Colors.orange),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Score: ${((analysis['score'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(1)}',
          style: TextStyle(fontSize: 10, color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildSelectedRouteDetails(Map<String, dynamic> route) {
    final analysis = route['analysis'] as Map<String, dynamic>? ?? {};
    final distance = (route['distance'] as num?)?.toDouble() ?? 0.0;
    final duration = (route['duration'] as num?)?.toDouble() ?? 0.0;
    final trafficLevel = (route['traffic_level'] as num?)?.toDouble() ?? 0.0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Selected Route Details',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildDetailItem(
                  'Distance',
                  '${distance.toStringAsFixed(1)} km',
                ),
              ),
              Expanded(
                child: _buildDetailItem(
                  'Duration',
                  '${duration.toStringAsFixed(0)} min',
                ),
              ),
              Expanded(
                child: _buildDetailItem(
                  'Traffic',
                  _getTrafficText(trafficLevel),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildDetailItem(
                  'Reliability',
                  '${(((analysis['reliability'] as num?)?.toDouble() ?? 0.0) * 100).toStringAsFixed(0)}%',
                ),
              ),
              Expanded(
                child: _buildDetailItem(
                  'Efficiency',
                  '${(analysis['efficiency'] as num?)?.toDouble().toStringAsFixed(1) ?? '0.0'} km/min',
                ),
              ),
              Expanded(
                child: _buildDetailItem(
                  'Scenic',
                  '${(((analysis['scenic_score'] as num?)?.toDouble() ?? 0.0) * 100).toStringAsFixed(0)}%',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[600])),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildActionButtons(Map<String, dynamic> selectedRoute) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _optimizeRoutes(),
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Reoptimize'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.blue),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => widget.onRouteSelected(selectedRoute),
            icon: const Icon(Icons.check, size: 16),
            label: const Text('Select Route'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  String _getPreferenceLabel(RoutePreference preference) {
    switch (preference) {
      case RoutePreference.fastest:
        return '🚀 Fastest';
      case RoutePreference.cheapest:
        return '💰 Cheapest';
      case RoutePreference.scenic:
        return '🌅 Scenic';
      case RoutePreference.balanced:
        return '⚖️ Balanced';
    }
  }

  IconData _getTrafficIcon(double trafficLevel) {
    if (trafficLevel >= 0.7) return Icons.traffic;
    if (trafficLevel >= 0.4) return Icons.slow_motion_video;
    return Icons.directions_car;
  }

  Color _getTrafficColor(double trafficLevel) {
    if (trafficLevel >= 0.7) return Colors.red;
    if (trafficLevel >= 0.4) return Colors.orange;
    return Colors.green;
  }

  String _getTrafficText(double trafficLevel) {
    if (trafficLevel >= 0.7) return 'Heavy';
    if (trafficLevel >= 0.4) return 'Moderate';
    return 'Light';
  }
}
