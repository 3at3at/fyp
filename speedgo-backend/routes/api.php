<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\RideController;
use App\Http\Controllers\Api\CustomerController;
use App\Http\Controllers\Api\GpsTrackingController;
use App\Http\Controllers\Api\ChatController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\NotificationV1Controller;
use App\Http\Controllers\Api\CustomerController as Ctl;
use App\Http\Controllers\Api\DriverController;
use App\Http\Controllers\Api\FeedbackController;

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
// Basic API health check
Route::get('/test', function () {
    return response()->json([
        'message' => 'SpeedGo API is working',
        'timestamp' => now(),
        'version' => '1.0.0',
    ]);
});

// Public route to serve avatars if web server isn't configured
Route::get('/avatars/{filename}', [Ctl::class, 'serveAvatar'])->where('filename', '.*');

// User info route
Route::middleware('auth:sanctum')->get('/user', function (Request $request) {
    return $request->user();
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
    // Password reset via email code
    Route::post('/password/forgot', [AuthController::class, 'forgotPassword']);
    Route::post('/password/reset', [AuthController::class, 'resetPassword']);
    Route::post('/password/forgot-by-phone', [AuthController::class, 'forgotPasswordByPhone']);
    Route::post('/password/verify-code', [AuthController::class, 'verifyResetCode']);
    // Revoke all tokens for this user
    Route::post('/logout-all', [AuthController::class, 'logoutAll']);
});

// Protected routes (require authentication)
Route::middleware('auth:sanctum')->group(function () {
    
    // Customer routes
    Route::prefix('customer')->group(function () {
        Route::get('/', [CustomerController::class, 'getProfile']);
        Route::put('/update', [CustomerController::class, 'updateProfile']);
        Route::get('/active-rides', [RideController::class, 'getActiveRides']);
        Route::post('/change-password', [CustomerController::class, 'changePassword']);
        Route::delete('/delete', [CustomerController::class, 'deleteAccount']);
        Route::post('/avatar', [CustomerController::class, 'uploadAvatar']);
    });
    
    // Driver routes
    Route::prefix('driver')->group(function () {
        Route::get('/profile', [DriverController::class, 'getProfile']);
        Route::put('/profile', [DriverController::class, 'updateProfile']);
        Route::post('/profile/avatar', [DriverController::class, 'uploadAvatar']);
        Route::get('/rides', [RideController::class, 'getDriverRides']);
        Route::get('/ride-history', [RideController::class, 'getDriverRideHistory']);
        Route::get('/stats', [RideController::class, 'getDriverStats']);
        Route::get('/ride-requests', [RideController::class, 'getRideRequests']);
        Route::post('/accept-ride', [RideController::class, 'acceptRide']);
        Route::post('/reject-ride', [RideController::class, 'rejectRide']);
        Route::post('/update-location', [RideController::class, 'updateDriverLocation']);
    });
    
    // Ride management routes
    Route::prefix('ride')->group(function () {
        Route::post('/', [RideController::class, 'store']);
        Route::post('/book', [RideController::class, 'bookRide']);
        Route::post('/cancel', [RideController::class, 'cancelRide']);
        Route::post('/estimate-fare', [RideController::class, 'estimateFare']);
        Route::post('/update-status', [RideController::class, 'updateRideStatus']);
    });
    
    // Ride history and stats
    Route::get('/rides', [CustomerController::class, 'getRideHistory']);
    // Ride details (used by apps to poll status of a specific ride)
    Route::get('/rides/{id}', [RideController::class, 'getRideById']);
    Route::get('/ride-stats', [CustomerController::class, 'getRideStats']);
    
    // Emergency contacts
    Route::prefix('emergency-contacts')->group(function () {
        Route::get('/', [CustomerController::class, 'getEmergencyContacts']);
        Route::post('/', [CustomerController::class, 'addEmergencyContact']);
        Route::put('/{id}', [CustomerController::class, 'updateEmergencyContact']);
        Route::delete('/{id}', [CustomerController::class, 'deleteEmergencyContact']);
    });
    
    // GPS Tracking routes
    Route::prefix('gps')->group(function () {
        Route::post('/update-location', [GpsTrackingController::class, 'updateDriverLocation']);
        Route::get('/driver-location/{driverId}', [GpsTrackingController::class, 'getDriverLocation']);
        Route::get('/ride-eta/{rideId}', [GpsTrackingController::class, 'getRideETA']);
        Route::get('/nearby-drivers', [GpsTrackingController::class, 'getNearbyDrivers']);
    });
    
    // Chat routes
    Route::prefix('chat')->group(function () {
        Route::get('/messages/{rideId}', [ChatController::class, 'getMessages']);
        Route::post('/send', [ChatController::class, 'sendMessage']);
        Route::post('/mark-read/{rideId}', [ChatController::class, 'markAsRead']);
        Route::get('/unread-count/{rideId}/{userId}', [ChatController::class, 'getUnreadCount']);
        Route::delete('/clear-all', [ChatController::class, 'clearAllMessages']);
    });

    // Notification routes
    Route::prefix('notifications')->group(function () {
        Route::post('/send', [NotificationController::class, 'sendNotification']);
        Route::post('/send-bulk', [NotificationController::class, 'sendBulkNotification']);
        Route::post('/send-chat', [NotificationController::class, 'sendChatNotification']);
        Route::post('/send-ride-accepted', [NotificationController::class, 'sendRideAcceptedNotification']);
        Route::post('/send-ride-status', [NotificationController::class, 'sendRideStatusNotification']);
        Route::get('/settings', [NotificationController::class, 'getNotificationSettings']);
        Route::put('/settings', [NotificationController::class, 'updateNotificationSettings']);

        // HTTP v1 direct test endpoint (uses service account)
        Route::post('/v1/send-to-token', [NotificationV1Controller::class, 'sendToToken']);
    });

    // FCM Token management
    Route::post('/user/update-fcm-token', [NotificationController::class, 'updateCustomerFcmToken']);
    Route::post('/driver/update-fcm-token', [NotificationController::class, 'updateDriverFcmToken']);

    // Feedback (rating) routes
    Route::post('/feedback', [FeedbackController::class, 'store']);
});

