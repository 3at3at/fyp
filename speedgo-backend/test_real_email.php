<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing Real Email Sending ===\n\n";

// Test with your Gmail address
$testData = [
    'name' => 'Test User',
    'email' => 'miryamharajly@gmail.com', // Your Gmail address
    'phone' => '81338647',
    'password' => 'password123'
];

echo "📧 Testing with your Gmail: " . $testData['email'] . "\n";
echo "📱 Phone: " . $testData['phone'] . "\n\n";

echo "⚠️  Make sure you've configured Gmail SMTP in your .env file!\n\n";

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
        
        echo "=== Check Your Email ===\n";
        echo "1. Check your Gmail inbox\n";
        echo "2. Look for email from: " . $testData['email'] . "\n";
        echo "3. Subject: 'SpeedGo Verification Code'\n";
        echo "4. OTP should be in the email body\n\n";
        
        echo "=== If Email Not Received ===\n";
        echo "1. Check spam/junk folder\n";
        echo "2. Verify Gmail SMTP settings in .env\n";
        echo "3. Make sure 2FA is enabled and app password is correct\n\n";
        
    } else {
        echo "❌ Registration failed: " . $responseData['message'] . "\n\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n\n";
    echo "This might be due to email configuration issues.\n";
    echo "Check your .env file and Gmail app password.\n\n";
}

echo "=== Test Complete ===\n";
