<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Checking Twilio Message Logs ===\n\n";

try {
    $accountSid = env('TWILIO_ACCOUNT_SID');
    $authToken = env('TWILIO_AUTH_TOKEN');
    
    // Create Twilio client
    $client = new Twilio\Rest\Client($accountSid, $authToken);
    
    // Get recent messages
    echo "=== Recent Messages ===\n";
    $messages = $client->api->v2010->accounts($accountSid)->messages->read([], 10);
    
    if (empty($messages)) {
        echo "No recent messages found.\n";
    } else {
        foreach ($messages as $message) {
            echo "Date: " . $message->dateCreated->format('Y-m-d H:i:s') . "\n";
            echo "To: " . $message->to . "\n";
            echo "From: " . $message->from . "\n";
            echo "Status: " . $message->status . "\n";
            echo "Body: " . substr($message->body, 0, 50) . "...\n";
            echo "---\n";
        }
    }
    
    // Check account balance
    echo "\n=== Account Balance ===\n";
    $account = $client->api->v2010->accounts($accountSid)->fetch();
    echo "Status: " . $account->status . "\n";
    echo "Type: " . ($account->status === 'active' ? 'PAID' : 'TRIAL') . "\n";
    
    // Get balance if available
    if (isset($account->balance)) {
        echo "Balance: $" . $account->balance . "\n";
    }
    
} catch (Exception $e) {
    echo "Error: " . $e->getMessage() . "\n";
}

echo "\n=== Check Complete ===\n";
