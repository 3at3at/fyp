<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\RideController;
use App\Http\Controllers\Api\CustomerController;
use App\Http\Controllers\Api\GpsTrackingController;

/*
|--------------------------------------------------------------------------
| API Routes
|--------------------------------------------------------------------------
|
| Here is where you can register API routes for your application. These
| routes are loaded by the RouteServiceProvider and all of them will
| be assigned to the "api" middleware group. Make something great!
|
*/

Route::middleware('auth:sanctum')->get('/user', function (Request $request) {
    return $request->user();
});

// Test route for debugging
Route::middleware('auth:sanctum')->get('/test-auth', function (Request $request) {
    return response()->json([
        'message' => 'Authentication successful',
        'user' => $request->user(),
    ]);
});

// Test route without authentication
Route::get('/test', function () {
    return response()->json([
        'message' => 'API is working',
        'timestamp' => now(),
    ]);
});

// Test emergency contacts table
Route::get('/test-emergency-contacts', function () {
    try {
        $contacts = \App\Models\emergency_contacts::all();
        return response()->json([
            'message' => 'Emergency contacts table accessible',
            'count' => $contacts->count(),
            'contacts' => $contacts,
        ]);
    } catch (\Exception $e) {
        return response()->json([
            'message' => 'Error accessing emergency contacts table',
            'error' => $e->getMessage(),
        ], 500);
    }
});

// Test PUT and DELETE methods
Route::put('/test-put', function (Request $request) {
    return response()->json([
        'message' => 'PUT method working',
        'data' => $request->all(),
        'method' => $request->method(),
        'url' => $request->url(),
    ]);
});

Route::delete('/test-delete', function (Request $request) {
    return response()->json([
        'message' => 'DELETE method working',
        'method' => $request->method(),
        'url' => $request->url(),
    ]);
});

// Test emergency contacts without authentication
Route::put('/test-emergency-update/{id}', function (Request $request, $id) {
    return response()->json([
        'message' => 'Emergency update test working',
        'id' => $id,
        'id_type' => gettype($id),
        'data' => $request->all(),
        'method' => $request->method(),
    ]);
});

Route::delete('/test-emergency-delete/{id}', function (Request $request, $id) {
    return response()->json([
        'message' => 'Emergency delete test working',
        'id' => $id,
        'id_type' => gettype($id),
        'method' => $request->method(),
    ]);
});

// Auth routes
Route::prefix('auth')->group(function () {
    Route::post('/register', [AuthController::class, 'register']);
    Route::post('/login', [AuthController::class, 'login']);
    Route::post('/customer/login', [AuthController::class, 'customerLogin']);
    Route::post('/driver/login', [AuthController::class, 'driverLogin']);
    Route::post('/verify-otp', [AuthController::class, 'verifyOtp']);
    Route::post('/resend-otp', [AuthController::class, 'resendOtp']);
    Route::post('/manual-verify', [AuthController::class, 'manualVerify']); // For trial account
    Route::post('/logout', [AuthController::class, 'logout']);
});

// Protected routes
Route::middleware('auth:sanctum')->group(function () {
    // GPS Tracking routes
    Route::prefix('gps')->group(function () {
        Route::post('/update-location', [GpsTrackingController::class, 'updateDriverLocation']);
        Route::get('/driver-location/{driverId}', [GpsTrackingController::class, 'getDriverLocation']);
        Route::get('/ride-eta/{rideId}', [GpsTrackingController::class, 'getRideETA']);
        Route::get('/nearby-drivers', [GpsTrackingController::class, 'getNearbyDrivers']);
    });
               // Customer routes
           Route::get('/customer', [CustomerController::class, 'getProfile']);
           Route::get('/customer/active-rides', [RideController::class, 'getActiveRides']);
    Route::put('/customer/update', [CustomerController::class, 'updateProfile']);
    Route::get('/rides', [CustomerController::class, 'getRideHistory']);
    Route::get('/ride-stats', [CustomerController::class, 'getRideStats']);
    
    // Emergency contacts
    Route::get('/emergency-contacts', [CustomerController::class, 'getEmergencyContacts']);
    Route::post('/emergency-contacts', [CustomerController::class, 'addEmergencyContact']);
    Route::put('/emergency-contacts/{id}', [CustomerController::class, 'updateEmergencyContact']);
    Route::delete('/emergency-contacts/{id}', [CustomerController::class, 'deleteEmergencyContact']);

    // Driver routes
    Route::get('/driver/rides', [RideController::class, 'getDriverRides']);
    Route::get('/driver/ride-history', [RideController::class, 'getDriverRideHistory']);
    Route::get('/driver/ride-requests', [RideController::class, 'getRideRequests']);
    
    // Ride routes
    Route::post('/ride/update-status', [RideController::class, 'updateRideStatus']);
    Route::post('/ride', [RideController::class, 'store']);
    Route::post('/ride/book', [RideController::class, 'bookRide']);
    Route::post('/ride/cancel', [RideController::class, 'cancelRide']);
    Route::post('/ride/estimate-fare', [RideController::class, 'estimateFare']);
    Route::post('/driver/accept-ride', [RideController::class, 'acceptRide']);
    Route::post('/driver/reject-ride', [RideController::class, 'rejectRide']);
    Route::post('/driver/update-location', [RideController::class, 'updateDriverLocation']);
});
