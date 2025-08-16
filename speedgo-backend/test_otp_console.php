<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== SpeedGo OTP Test (Console Output) ===\n\n";

// Test registration with any email
$testData = [
    'name' => 'Test User',
    'email' => 'test' . time() . '@example.com',
    'phone' => '81338646',
    'password' => 'password123'
];

echo "📧 Testing with email: " . $testData['email'] . "\n";
echo "📱 Phone: " . $testData['phone'] . "\n\n";

try {
    $request = new \Illuminate\Http\Request();
    $request->merge($testData);
    
    $authController = new \App\Http\Controllers\Api\AuthController();
    $response = $authController->register($request);
    $responseData = $response->getData(true);
    
    if ($responseData['status']) {
        echo "✅ Registration successful!\n";
        echo "🔢 OTP Code: " . $responseData['user']['otp'] . "\n";
        echo "📧 Email OTP sent to: " . $testData['email'] . "\n\n";
        
        echo "=== IMPORTANT ===\n";
        echo "The OTP code above is ready to use!\n";
        echo "You can enter it in your Flutter app.\n\n";
        
        echo "=== For Your Flutter App ===\n";
        echo "1. Start server: php artisan serve --host=192.168.10.60 --port=8000\n";
        echo "2. Use the same credentials in your app:\n";
        echo "   - Phone: " . $testData['phone'] . "\n";
        echo "   - Email: " . $testData['email'] . "\n";
        echo "   - Password: password123\n";
        echo "3. Enter OTP: " . $responseData['user']['otp'] . "\n\n";
        
    } else {
        echo "❌ Registration failed: " . $responseData['message'] . "\n\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n\n";
}

echo "=== Test Complete ===\n";
