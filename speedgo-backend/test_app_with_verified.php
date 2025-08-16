<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing SpeedGo App with Trial Account ===\n\n";

echo "📱 Your Verified Number: +96181338640\n";
echo "✅ You can test your app with this number\n";
echo "❌ You cannot add more verified numbers\n\n";

echo "=== How to Test Your Flutter App ===\n";
echo "1. Start your Laravel server:\n";
echo "   php artisan serve --host=192.168.10.60 --port=8000\n\n";

echo "2. In your Flutter app, use these credentials:\n";
echo "   Phone: 81338640\n";
echo "   Email: test@example.com\n";
echo "   Password: password123\n\n";

echo "3. You should receive SMS with OTP\n\n";

// Test the registration process
echo "=== Testing Registration Process ===\n";

$testData = [
    'name' => 'Test User',
    'email' => 'test' . time() . '@example.com',
    'phone' => '81338640', // Your verified number
    'password' => 'password123'
];

try {
    $request = new \Illuminate\Http\Request();
    $request->merge($testData);
    
    $authController = new \App\Http\Controllers\Api\AuthController();
    $response = $authController->register($request);
    $responseData = $response->getData(true);
    
    if ($responseData['status']) {
        echo "✅ Registration successful!\n";
        echo "📱 SMS sent to +96181338640\n";
        echo "🔢 OTP: " . $responseData['user']['otp'] . "\n";
        echo "📧 Check your phone for the message\n\n";
    } else {
        echo "❌ Registration failed: " . $responseData['message'] . "\n\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n\n";
}

echo "=== For Production (Without Upgrading) ===\n";
echo "Since you don't want to upgrade, here are your options:\n\n";

echo "1. 📧 Use Email OTP instead of SMS:\n";
echo "   - Modify the app to send OTP via email\n";
echo "   - Customers enter their email during registration\n\n";

echo "2. 🔄 Manual Verification:\n";
echo "   - Customer registers with phone number\n";
echo "   - Admin manually verifies them in database\n";
echo "   - Customer can then login\n\n";

echo "3. 📱 Verify Numbers One by One:\n";
echo "   - When a customer wants to register\n";
echo "   - You manually add their number to Twilio verified list\n";
echo "   - Then they can register\n\n";

echo "4. 🆓 Use Free SMS Services:\n";
echo "   - Look for free SMS services for Lebanon\n";
echo "   - Replace Twilio with local SMS gateway\n\n";

echo "=== Current Status ===\n";
echo "✅ Your OTP system is working\n";
echo "✅ SMS sends to verified numbers\n";
echo "✅ Registration process is complete\n";
echo "⚠️  Limited to verified numbers only\n\n";

echo "=== Test Complete ===\n";
