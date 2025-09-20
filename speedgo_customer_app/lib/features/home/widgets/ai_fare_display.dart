import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../services/ai_fare_service.dart';

class AIFareDisplay extends StatefulWidget {
  final LatLng pickup;
  final LatLng dropoff;
  final DateTime rideTime;
  final VoidCallback? onFareCalculated;
  final Function(Map<String, dynamic>)? onFareDataCalculated;

  const AIFareDisplay({
    super.key,
    required this.pickup,
    required this.dropoff,
    required this.rideTime,
    this.onFareCalculated,
    this.onFareDataCalculated,
  });

  @override
  State<AIFareDisplay> createState() => _AIFareDisplayState();
}

class _AIFareDisplayState extends State<AIFareDisplay> {
  Map<String, dynamic>? _fareData;
  bool _isLoading = true;
  bool _showBreakdown = false;

  @override
  void initState() {
    super.initState();
    _calculateAIFare();
  }

  Future<void> _calculateAIFare() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final fareData = await AIFareService.predictSmartFare(
        pickup: widget.pickup,
        dropoff: widget.dropoff,
        rideTime: widget.rideTime,
      );

      setState(() {
        _fareData = fareData;
        _isLoading = false;
      });

      widget.onFareCalculated?.call();
      widget.onFareDataCalculated?.call(fareData);
    } catch (e) {
      print('❌ Error calculating AI fare: $e');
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

    if (_fareData == null) {
      return _buildErrorCard();
    }

    return _buildFareCard();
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
              '🤖 AI is calculating your fare...',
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
              'Unable to calculate AI fare',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _calculateAIFare,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFareCard() {
    final baseFare = _fareData!['base_fare'] as double;
    final aiFare = _fareData!['ai_fare'] as double;
    final confidence = _fareData!['confidence'] as double;
    final factors = _fareData!['factors'] as Map<String, dynamic>;

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with AI icon and confidence
            Row(
              children: [
                const Icon(Icons.psychology, color: Colors.blue, size: 24),
                const SizedBox(width: 8),
                Text(
                  'AI Smart Fare',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                _buildConfidenceIndicator(confidence),
              ],
            ),
            const SizedBox(height: 16),

            // Main fare display
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Estimated Fare',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '\$${aiFare.toStringAsFixed(2)}',
                        style: Theme.of(
                          context,
                        ).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.green[700],
                        ),
                      ),
                    ],
                  ),
                ),
                if (baseFare != aiFare) ...[
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Basic Fare',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '\$${baseFare.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          decoration: TextDecoration.lineThrough,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),

            // Savings indicator
            if (baseFare != aiFare) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color:
                      aiFare < baseFare
                          ? Colors.green[100]
                          : Colors.orange[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  aiFare < baseFare
                      ? '💰 You save \$${(baseFare - aiFare).toStringAsFixed(2)}'
                      : '📈 Dynamic pricing applied',
                  style: TextStyle(
                    color:
                        aiFare < baseFare
                            ? Colors.green[700]
                            : Colors.orange[700],
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],

            // Fare breakdown toggle
            const SizedBox(height: 16),
            InkWell(
              onTap: () {
                setState(() {
                  _showBreakdown = !_showBreakdown;
                });
              },
              child: Row(
                children: [
                  Icon(
                    _showBreakdown ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: Colors.blue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Fare Breakdown',
                    style: TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            // Fare breakdown details
            if (_showBreakdown) ...[
              const SizedBox(height: 12),
              _buildFareBreakdown(factors),
            ],

            // Refresh button
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _calculateAIFare,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Recalculate'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.blue),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfidenceIndicator(double confidence) {
    Color color;
    String text;

    if (confidence >= 0.8) {
      color = Colors.green;
      text = 'High';
    } else if (confidence >= 0.6) {
      color = Colors.orange;
      text = 'Medium';
    } else {
      color = Colors.red;
      text = 'Low';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.trending_up, color: color, size: 16),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFareBreakdown(Map<String, dynamic> factors) {
    return Column(
      children: [
        _buildBreakdownItem(
          'Distance',
          '${factors['distance'].toStringAsFixed(1)} km',
          null,
        ),
        _buildBreakdownItem(
          'Duration',
          '${factors['duration'].toStringAsFixed(0)} min',
          null,
        ),
        _buildBreakdownItem(
          'Traffic Impact',
          '\$${factors['traffic_impact'].toStringAsFixed(2)}',
          _getTrafficLevelText(factors['traffic_level']),
        ),
        _buildBreakdownItem(
          'Demand Impact',
          '\$${factors['demand_impact'].toStringAsFixed(2)}',
          _getDemandLevelText(factors['demand_level']),
        ),
        if (factors['weather_impact_amount'] > 0)
          _buildBreakdownItem(
            'Weather Impact',
            '\$${factors['weather_impact_amount'].toStringAsFixed(2)}',
            'Weather conditions',
          ),
        _buildBreakdownItem(
          'Time Multiplier',
          '${factors['time_multiplier'].toStringAsFixed(1)}x',
          _getTimeMultiplierText(factors['time_multiplier']),
        ),
      ],
    );
  }

  Widget _buildBreakdownItem(String label, String value, String? subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),
                ],
              ],
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  String _getTrafficLevelText(double level) {
    if (level >= 0.7) return 'Heavy Traffic';
    if (level >= 0.4) return 'Moderate Traffic';
    return 'Light Traffic';
  }

  String _getDemandLevelText(double level) {
    if (level >= 0.8) return 'Very High Demand';
    if (level >= 0.6) return 'High Demand';
    if (level >= 0.4) return 'Medium Demand';
    return 'Low Demand';
  }

  String _getTimeMultiplierText(double multiplier) {
    if (multiplier >= 1.3) return 'Late Night Premium';
    if (multiplier >= 1.2) return 'Peak Hours';
    return 'Standard Rate';
  }
}
