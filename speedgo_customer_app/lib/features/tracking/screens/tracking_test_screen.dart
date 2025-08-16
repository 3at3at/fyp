import 'package:flutter/material.dart';
import 'live_tracking_screen.dart';

class TrackingTestScreen extends StatefulWidget {
  const TrackingTestScreen({Key? key}) : super(key: key);

  @override
  State<TrackingTestScreen> createState() => _TrackingTestScreenState();
}

class _TrackingTestScreenState extends State<TrackingTestScreen> {
  final TextEditingController _rideIdController = TextEditingController(text: '1');
  final TextEditingController _driverIdController = TextEditingController(text: '1');
  final TextEditingController _driverNameController = TextEditingController(text: 'John Driver');

  @override
  void dispose() {
    _rideIdController.dispose();
    _driverIdController.dispose();
    _driverNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GPS Tracking Test'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🚗 GPS Tracking System',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Test your real-time GPS tracking with Google Maps!',
                      style: TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Test Parameters',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    TextField(
                      controller: _rideIdController,
                      decoration: const InputDecoration(
                        labelText: 'Ride ID',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.confirmation_number),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    
                    const SizedBox(height: 12),
                    
                    TextField(
                      controller: _driverIdController,
                      decoration: const InputDecoration(
                        labelText: 'Driver ID',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    
                    const SizedBox(height: 12),
                    
                    TextField(
                      controller: _driverNameController,
                      decoration: const InputDecoration(
                        labelText: 'Driver Name',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.drive_eta),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            ElevatedButton.icon(
              onPressed: () {
                final rideId = int.tryParse(_rideIdController.text) ?? 1;
                final driverId = int.tryParse(_driverIdController.text) ?? 1;
                final driverName = _driverNameController.text.isNotEmpty 
                    ? _driverNameController.text 
                    : 'John Driver';
                
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => LiveTrackingScreen(
                      rideId: rideId,
                      driverId: driverId,
                      driverName: driverName,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.map),
              label: const Text(
                'Start Live Tracking',
                style: TextStyle(fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            
            const SizedBox(height: 20),
            
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📱 Features',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 12),
                    _FeatureItem(
                      icon: Icons.location_on,
                      title: 'Real-time Driver Location',
                      description: 'See driver\'s current position on Google Maps',
                    ),
                    _FeatureItem(
                      icon: Icons.access_time,
                      title: 'Live ETA Updates',
                      description: 'Estimated arrival time updates every minute',
                    ),
                    _FeatureItem(
                      icon: Icons.directions_car,
                      title: 'Distance Tracking',
                      description: 'Real-time distance between driver and pickup',
                    ),
                    _FeatureItem(
                      icon: Icons.refresh,
                      title: 'Auto Refresh',
                      description: 'Location updates automatically every 1 minute',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _FeatureItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: Colors.blue, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
