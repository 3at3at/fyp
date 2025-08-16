<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing with Verified Number ===\n\n";

echo "📱 Your Verified Number: +96181338640\n";
echo "⚠️  You can't add more numbers due to trial limits\n\n";

echo "=== Solutions ===\n";
echo "1. ✅ Use your verified number for testing\n";
echo "2. 🔄 Upgrade to paid account to remove limits\n";
echo "3. 📧 Use email OTP as fallback\n\n";

// Test with verified number
$verifiedNumber = '+96181338640';
$testOtp = rand(1000, 9999);

echo "=== Testing SMS to Verified Number ===\n";
echo "Sending OTP: {$testOtp} to {$verifiedNumber}\n\n";

try {
    $smsService = new App\Services\SmsService();
    $result = $smsService->sendOtp($verifiedNumber, $testOtp, 'sms');
    
    if ($result) {
        echo "✅ SMS sent successfully!\n";
        echo "📱 Check your phone for the message.\n";
        echo "🔢 OTP Code: {$testOtp}\n";
    } else {
        echo "❌ SMS failed, using fallback.\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n";
}

echo "\n=== For Production ===\n";
echo "To fix the verification limit issue:\n";
echo "1. Go to Twilio Console\n";
echo "2. Click 'Trial: $14.34 Upgrade'\n";
echo "3. Complete the upgrade process\n";
echo "4. You'll be able to send SMS to any number\n\n";

echo "=== Test Complete ===\n";
