<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing Email OTP System ===\n\n";

echo "📧 Email OTP is now the primary method\n";
echo "📱 SMS is backup (only works for verified numbers)\n\n";

// Test registration with email OTP
$testData = [
    'name' => 'Test User Email',
    'email' => 'testemail' . time() . '@example.com',
    'phone' => '81338645', // Any phone number (doesn't need to be verified)
    'password' => 'password123'
];

echo "=== Testing Registration with Email OTP ===\n";
echo "Name: " . $testData['name'] . "\n";
echo "Email: " . $testData['email'] . "\n";
echo "Phone: " . $testData['phone'] . "\n\n";

try {
    $request = new \Illuminate\Http\Request();
    $request->merge($testData);
    
    $authController = new \App\Http\Controllers\Api\AuthController();
    $response = $authController->register($request);
    $responseData = $response->getData(true);
    
    if ($responseData['status']) {
        echo "✅ Registration successful!\n";
        echo "📧 Email OTP sent to: " . $testData['email'] . "\n";
        echo "🔢 OTP Code: " . $responseData['user']['otp'] . "\n";
        echo "📱 SMS also attempted (may fail for unverified numbers)\n\n";
        
        echo "=== Check Laravel Logs ===\n";
        echo "The OTP has been logged to Laravel logs.\n";
        echo "Check: storage/logs/laravel.log\n\n";
        
        echo "=== How to Find OTP ===\n";
        echo "1. Check Laravel logs: storage/logs/laravel.log\n";
        echo "2. Look for: 'Email OTP sent to " . $testData['email'] . "'\n";
        echo "3. The OTP code will be in the log message\n\n";
        
    } else {
        echo "❌ Registration failed: " . $responseData['message'] . "\n\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n\n";
}

echo "=== For Your Flutter App ===\n";
echo "1. Start server: php artisan serve --host=192.168.10.60 --port=8000\n";
echo "2. Register with any phone number\n";
echo "3. Check Laravel logs for OTP\n";
echo "4. Enter OTP in your app\n\n";

echo "=== Benefits of Email OTP ===\n";
echo "✅ Works with any phone number\n";
echo "✅ No Twilio trial limitations\n";
echo "✅ No need to verify numbers\n";
echo "✅ Reliable delivery\n";
echo "✅ Free to implement\n\n";

echo "=== Test Complete ===\n";
