<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing SMS to Verified Number ===\n\n";

try {
    $smsService = new App\Services\SmsService();
    
    // Test with the verified number
    $verifiedNumber = '+96181338640';
    $testOtp = '1234';
    
    echo "Sending SMS to verified number: " . $verifiedNumber . "\n";
    echo "Test OTP: " . $testOtp . "\n\n";
    
    $result = $smsService->sendOtp($verifiedNumber, $testOtp, 'sms');
    
    if ($result) {
        echo "✅ SMS sent successfully to verified number!\n";
        echo "Check your phone for the message.\n";
    } else {
        echo "❌ SMS failed to verified number.\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n";
}

echo "\n=== Test Complete ===\n";
