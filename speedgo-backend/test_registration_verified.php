<?php

require_once 'vendor/autoload.php';

// Bootstrap Laravel
$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

echo "=== Testing Registration with Verified Number ===\n\n";

// Test data with VERIFIED phone number
$testData = [
    'name' => 'Test User Verified',
    'email' => 'testverified' . time() . '@example.com', // Unique email
    'phone' => '81338640', // VERIFIED phone number
    'password' => 'password123'
];

echo "Testing registration with:\n";
echo "Name: " . $testData['name'] . "\n";
echo "Email: " . $testData['email'] . "\n";
echo "Phone: " . $testData['phone'] . "\n";
echo "Full Phone: +961" . $testData['phone'] . " (VERIFIED)\n\n";

try {
    // Create a mock request
    $request = new \Illuminate\Http\Request();
    $request->merge($testData);
    
    // Get the AuthController
    $authController = new \App\Http\Controllers\Api\AuthController();
    
    // Call the register method
    $response = $authController->register($request);
    
    // Get the response data
    $responseData = $response->getData(true);
    
    echo "=== Registration Response ===\n";
    echo "Status: " . ($responseData['status'] ? 'SUCCESS' : 'FAILED') . "\n";
    echo "Message: " . $responseData['message'] . "\n";
    
    if ($responseData['status']) {
        echo "User ID: " . $responseData['user']['id'] . "\n";
        echo "OTP: " . $responseData['user']['otp'] . "\n";
        echo "\n✅ Registration successful! OTP should have been sent via SMS.\n";
        echo "Check your phone (+961" . $testData['phone'] . ") for the SMS message.\n";
        echo "The SMS should contain: 'Your SpeedGo verification code is: " . $responseData['user']['otp'] . ". Valid for 10 minutes.'\n";
        
        // Also test sending OTP directly
        echo "\n=== Testing Direct OTP Send ===\n";
        $smsService = new \App\Services\SmsService();
        $directResult = $smsService->sendOtp('+961' . $testData['phone'], $responseData['user']['otp'], 'sms');
        echo "Direct OTP Send Result: " . ($directResult ? 'SUCCESS' : 'FAILED') . "\n";
        
    } else {
        echo "❌ Registration failed!\n";
        if (isset($responseData['errors'])) {
            print_r($responseData['errors']);
        }
    }
    
} catch (Exception $e) {
    echo "❌ Error: " . $e->getMessage() . "\n";
}

echo "\n=== Test Complete ===\n";
