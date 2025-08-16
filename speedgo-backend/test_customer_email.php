<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing Customer Email OTP ===\n\n";

// Simulate customer registration with their email
$testData = [
    'name' => 'John Customer',
    'email' => 'john.customer@gmail.com', // Customer's email
    'phone' => '81338648',
    'password' => 'password123'
];

echo "📧 Customer Email: " . $testData['email'] . "\n";
echo "📱 Customer Phone: " . $testData['phone'] . "\n";
echo "👤 Customer Name: " . $testData['name'] . "\n\n";

echo "⚠️  Make sure you've configured Gmail in your .env file!\n\n";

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
        
        echo "=== What happens in real app ===\n";
        echo "1. Customer enters their email: " . $testData['email'] . "\n";
        echo "2. Customer enters their phone: " . $testData['phone'] . "\n";
        echo "3. Customer clicks 'Register'\n";
        echo "4. OTP is sent to their email: " . $testData['email'] . "\n";
        echo "5. Customer checks their email\n";
        echo "6. Customer finds email from SpeedGo\n";
        echo "7. Customer enters OTP: " . $responseData['user']['otp'] . "\n";
        echo "8. Customer is registered and logged in!\n\n";
        
        echo "=== Check Email ===\n";
        echo "The customer should check their email at: " . $testData['email'] . "\n";
        echo "Look for email with subject: 'SpeedGo Verification Code'\n";
        echo "OTP code should be in the email body\n\n";
        
    } else {
        echo "❌ Registration failed: " . $responseData['message'] . "\n\n";
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n\n";
    echo "This might be due to email configuration issues.\n";
    echo "Check your .env file and Gmail settings.\n\n";
}

echo "=== Test Complete ===\n";
