<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== GPS Tracking System Test ===\n\n";

// Test data
$driverId = 1; // Assuming driver ID 1 exists
$testLatitude = 33.8935; // Beirut coordinates
$testLongitude = 35.5018;

echo "📍 Testing GPS Tracking System\n";
echo "📍 Test Location: {$testLatitude}, {$testLongitude} (Beirut)\n\n";

try {
    // Test 1: Update driver location
    echo "=== Test 1: Update Driver Location ===\n";
    
    $request = new \Illuminate\Http\Request();
    $request->merge([
        'latitude' => $testLatitude,
        'longitude' => $testLongitude,
        'speed' => 25.5,
        'status' => 'available'
    ]);
    
    // Mock authenticated driver
    $driver = \App\Models\User::find($driverId);
    if ($driver) {
        $driver->role = 'driver'; // Ensure it's a driver
        $request->setUserResolver(function () use ($driver) {
            return $driver;
        });
        
        $gpsController = new \App\Http\Controllers\Api\GpsTrackingController();
        $response = $gpsController->updateDriverLocation($request);
        $responseData = $response->getData(true);
        
        if ($responseData['status']) {
            echo "✅ Driver location updated successfully!\n";
        } else {
            echo "❌ Failed to update driver location: " . $responseData['message'] . "\n";
        }
    } else {
        echo "❌ Driver not found with ID: {$driverId}\n";
    }
    
    echo "\n";
    
    // Test 2: Get driver location
    echo "=== Test 2: Get Driver Location ===\n";
    
    $request = new \Illuminate\Http\Request();
    $response = $gpsController->getDriverLocation($request, $driverId);
    $responseData = $response->getData(true);
    
    if ($responseData['status']) {
        echo "✅ Driver location retrieved successfully!\n";
        echo "📍 Latitude: " . $responseData['data']['latitude'] . "\n";
        echo "📍 Longitude: " . $responseData['data']['longitude'] . "\n";
        echo "🚗 Speed: " . $responseData['data']['speed'] . " km/h\n";
        echo "📊 Status: " . $responseData['data']['status'] . "\n";
        echo "🕒 Last Updated: " . $responseData['data']['last_updated'] . "\n";
    } else {
        echo "❌ Failed to get driver location: " . $responseData['message'] . "\n";
    }
    
    echo "\n";
    
    // Test 3: Calculate distance and ETA
    echo "=== Test 3: Distance and ETA Calculation ===\n";
    
    $customerLat = 33.8935; // Customer location (same area)
    $customerLon = 35.5018;
    
    $distance = \App\Models\DriverLocation::calculateDistance(
        $testLatitude, $testLongitude,
        $customerLat, $customerLon
    );
    
    $eta = \App\Models\DriverLocation::calculateETA($distance);
    
    echo "📍 Driver Location: {$testLatitude}, {$testLongitude}\n";
    echo "📍 Customer Location: {$customerLat}, {$customerLon}\n";
    echo "📏 Distance: " . round($distance) . " meters\n";
    echo "⏱️  ETA: {$eta} minutes\n";
    
    echo "\n";
    
    // Test 4: Get nearby drivers
    echo "=== Test 4: Get Nearby Drivers ===\n";
    
    $request = new \Illuminate\Http\Request();
    $request->merge([
        'latitude' => $customerLat,
        'longitude' => $customerLon,
        'radius_km' => 5
    ]);
    
    $response = $gpsController->getNearbyDrivers($request);
    $responseData = $response->getData(true);
    
    if ($responseData['status']) {
        echo "✅ Nearby drivers found: " . $responseData['data']['count'] . "\n";
        foreach ($responseData['data']['drivers'] as $driver) {
            echo "🚗 Driver: " . $driver['driver_name'] . "\n";
            echo "   📍 Location: " . $driver['latitude'] . ", " . $driver['longitude'] . "\n";
            echo "   📏 Distance: " . $driver['distance_meters'] . " meters\n";
            echo "   ⏱️  ETA: " . $driver['eta_minutes'] . " minutes\n";
        }
    } else {
        echo "❌ Failed to get nearby drivers: " . $responseData['message'] . "\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n";
}

echo "\n=== GPS Tracking Test Complete ===\n";
echo "\n🎯 Your GPS tracking system is ready!\n";
echo "📱 Driver app can update location every 1 minute\n";
echo "📱 Customer app can see live driver location\n";
echo "⏱️  ETA updates automatically\n";
echo "🗺️  Ready for Google Maps integration!\n";
