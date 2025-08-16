<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Twilio Configuration Test (Laravel) ===\n";
echo "TWILIO_ACCOUNT_SID: " . (env('TWILIO_ACCOUNT_SID') ? 'SET' : 'NOT SET') . "\n";
echo "TWILIO_AUTH_TOKEN: " . (env('TWILIO_AUTH_TOKEN') ? 'SET' : 'NOT SET') . "\n";
echo "TWILIO_FROM_NUMBER: " . (env('TWILIO_FROM_NUMBER') ? 'SET' : 'NOT SET') . "\n";

// Test SmsService
try {
    $smsService = new App\Services\SmsService();
    
    echo "\n=== SmsService Test ===\n";
    echo "Is Configured: " . ($smsService->isConfigured() ? 'YES' : 'NO') . "\n";
    
    if ($smsService->isConfigured()) {
        echo "Testing WhatsApp OTP...\n";
        $result = $smsService->sendOtp('+96181338640', '1234', 'whatsapp');
        echo "Result: " . ($result ? 'SUCCESS' : 'FAILED') . "\n";
        
        echo "\nTesting SMS OTP...\n";
        $result = $smsService->sendOtp('+96181338640', '5678', 'sms');
        echo "Result: " . ($result ? 'SUCCESS' : 'FAILED') . "\n";
    } else {
        echo "Twilio not configured properly!\n";
        echo "Please check your .env file has:\n";
        echo "- TWILIO_ACCOUNT_SID\n";
        echo "- TWILIO_AUTH_TOKEN\n";
        echo "- TWILIO_FROM_NUMBER\n";
    }
    
} catch (Exception $e) {
    echo "Error: " . $e->getMessage() . "\n";
}

echo "\n=== Test Complete ===\n";
