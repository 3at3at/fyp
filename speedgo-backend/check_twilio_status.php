<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Twilio Account Status Check ===\n\n";

try {
    $accountSid = env('TWILIO_ACCOUNT_SID');
    $authToken = env('TWILIO_AUTH_TOKEN');
    
    echo "Account SID: " . substr($accountSid, 0, 10) . "...\n";
    echo "Auth Token: " . substr($authToken, 0, 10) . "...\n";
    echo "From Number: " . env('TWILIO_FROM_NUMBER') . "\n\n";
    
    // Create Twilio client
    $client = new Twilio\Rest\Client($accountSid, $authToken);
    
    // Get account info
    $account = $client->api->v2010->accounts($accountSid)->fetch();
    echo "Account Status: " . $account->status . "\n";
    echo "Account Type: " . ($account->status === 'active' ? 'PAID' : 'TRIAL') . "\n\n";
    
    // Get verified numbers
    echo "=== Verified Phone Numbers ===\n";
    $verifiedNumbers = $client->api->v2010->accounts($accountSid)->outgoingCallerIds->read();
    
    if (empty($verifiedNumbers)) {
        echo "No verified numbers found.\n";
        echo "You need to verify your phone number to receive SMS.\n";
    } else {
        foreach ($verifiedNumbers as $number) {
            echo "- " . $number->phoneNumber . " (" . $number->friendlyName . ")\n";
        }
    }
    
    echo "\n=== Solution ===\n";
    if ($account->status !== 'active') {
        echo "1. Upgrade to paid account: https://console.twilio.com/\n";
        echo "2. OR verify your phone number: https://console.twilio.com/user/account/phone-numbers/verified\n";
    } else {
        echo "Account is paid. You should be able to send SMS to any number.\n";
    }
    
} catch (Exception $e) {
    echo "Error: " . $e->getMessage() . "\n";
}

echo "\n=== Check Complete ===\n";
