<?php

require_once 'vendor/autoload.php';

// Load environment variables
$dotenv = Dotenv\Dotenv::createImmutable(__DIR__);
$dotenv->load();

echo "=== Twilio Configuration Test ===\n";
echo "TWILIO_ACCOUNT_SID: " . ($_ENV['TWILIO_ACCOUNT_SID'] ?? 'NOT SET') . "\n";
echo "TWILIO_AUTH_TOKEN: " . ($_ENV['TWILIO_AUTH_TOKEN'] ?? 'NOT SET') . "\n";
echo "TWILIO_FROM_NUMBER: " . ($_ENV['TWILIO_FROM_NUMBER'] ?? 'NOT SET') . "\n";

// Test SmsService
try {
    $smsService = new App\Services\SmsService();
    
    echo "\n=== SmsService Test ===\n";
    echo "Is Configured: " . ($smsService->isConfigured() ? 'YES' : 'NO') . "\n";
    
    if ($smsService->isConfigured()) {
        echo "Testing WhatsApp OTP...\n";
        $result = $smsService->sendOtp('+96181839601', '1234', 'whatsapp');
        echo "Result: " . ($result ? 'SUCCESS' : 'FAILED') . "\n";
    } else {
        echo "Twilio not configured properly!\n";
    }
    
} catch (Exception $e) {
    echo "Error: " . $e->getMessage() . "\n";
}

echo "\n=== Test Complete ===\n";
