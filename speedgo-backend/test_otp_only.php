<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing OTP SMS Only ===\n\n";

try {
    $smsService = new App\Services\SmsService();
    
    // Test with the verified number
    $verifiedNumber = '+96181338640';
    $testOtp = rand(1000, 9999);
    
    echo "Sending OTP SMS to: " . $verifiedNumber . "\n";
    echo "OTP Code: " . $testOtp . "\n";
    echo "Message: 'Your SpeedGo verification code is: " . $testOtp . ". Valid for 10 minutes.'\n\n";
    
    $result = $smsService->sendOtp($verifiedNumber, $testOtp, 'sms');
    
    if ($result) {
        echo "✅ OTP SMS sent successfully!\n";
        echo "📱 Check your phone (+96181338640) for the message.\n";
        echo "🔢 The OTP code is: " . $testOtp . "\n";
    } else {
        echo "❌ OTP SMS failed.\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n";
}

echo "\n=== Test Complete ===\n";
