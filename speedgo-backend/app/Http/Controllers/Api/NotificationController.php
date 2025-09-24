<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Models\Driver;
use App\Models\Customer;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Validator;

class NotificationController extends Controller
{
    public function __construct()
    {
        // Firebase re-enabled for chat notifications
        try {
            $this->messaging = app('firebase.messaging');
            Log::info('NotificationController initialized - Firebase enabled');
        } catch (\Exception $e) {
            Log::warning('Firebase messaging not available: ' . $e->getMessage());
            $this->messaging = null;
        }
    }

    /**
     * Update FCM token for customer
     */
    public function updateCustomerFcmToken(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'fcm_token' => 'required|string',
            'device_type' => 'required|in:android,ios',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $user = auth()->user();
            
            // Update user's FCM token
            $user->update([
                'fcm_token' => $request->fcm_token,
                'device_type' => $request->device_type,
            ]);

            Log::info('Customer FCM token updated', [
                'user_id' => $user->id,
                'fcm_token' => $request->fcm_token,
                'device_type' => $request->device_type,
            ]);

            return response()->json([
                'message' => 'FCM token updated successfully',
                'status' => true,
            ]);
        } catch (\Exception $e) {
            Log::error('Error updating customer FCM token', [
                'error' => $e->getMessage(),
                'user_id' => auth()->id(),
            ]);

            return response()->json([
                'message' => 'Failed to update FCM token',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Update FCM token for driver
     */
    public function updateDriverFcmToken(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'fcm_token' => 'required|string',
            'device_type' => 'required|in:android,ios',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $user = auth()->user();
            
            // Update user's FCM token
            $user->update([
                'fcm_token' => $request->fcm_token,
                'device_type' => $request->device_type,
            ]);

            Log::info('Driver FCM token updated', [
                'user_id' => $user->id,
                'fcm_token' => $request->fcm_token,
                'device_type' => $request->device_type,
            ]);

            return response()->json([
                'message' => 'FCM token updated successfully',
                'status' => true,
            ]);
        } catch (\Exception $e) {
            Log::error('Error updating driver FCM token', [
                'error' => $e->getMessage(),
                'user_id' => auth()->id(),
            ]);

            return response()->json([
                'message' => 'Failed to update FCM token',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Send notification to specific user
     */
    public function sendNotification(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'user_id' => 'required|exists:users,id',
            'title' => 'required|string|max:255',
            'body' => 'required|string|max:1000',
            'data' => 'nullable|array',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $user = User::find($request->user_id);
            
            if (!$user || !$user->fcm_token) {
                return response()->json([
                    'message' => 'User not found or no FCM token available',
                    'status' => false,
                ], 404);
            }

            $result = $this->sendFcmNotification(
                $user->fcm_token,
                $request->title,
                $request->body,
                $request->data ?? []
            );

            if ($result) {
                Log::info('Notification sent successfully', [
                    'user_id' => $user->id,
                    'title' => $request->title,
                    'body' => $request->body,
                ]);

                return response()->json([
                    'message' => 'Notification sent successfully',
                    'status' => true,
                ]);
            } else {
                return response()->json([
                    'message' => 'Failed to send notification',
                    'status' => false,
                ], 500);
            }
        } catch (\Exception $e) {
            Log::error('Error sending notification', [
                'error' => $e->getMessage(),
                'user_id' => $request->user_id,
            ]);

            return response()->json([
                'message' => 'Failed to send notification',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Send notification to multiple users
     */
    public function sendBulkNotification(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'user_ids' => 'required|array',
            'user_ids.*' => 'exists:users,id',
            'title' => 'required|string|max:255',
            'body' => 'required|string|max:1000',
            'data' => 'nullable|array',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $users = User::whereIn('id', $request->user_ids)
                ->whereNotNull('fcm_token')
                ->get();

            $successCount = 0;
            $failedCount = 0;

            foreach ($users as $user) {
                $result = $this->sendFcmNotification(
                    $user->fcm_token,
                    $request->title,
                    $request->body,
                    $request->data ?? []
                );

                if ($result) {
                    $successCount++;
                } else {
                    $failedCount++;
                }
            }

            Log::info('Bulk notification sent', [
                'total_users' => count($users),
                'success_count' => $successCount,
                'failed_count' => $failedCount,
            ]);

            return response()->json([
                'message' => "Notifications sent: $successCount successful, $failedCount failed",
                'status' => true,
                'success_count' => $successCount,
                'failed_count' => $failedCount,
            ]);
        } catch (\Exception $e) {
            Log::error('Error sending bulk notification', [
                'error' => $e->getMessage(),
            ]);

            return response()->json([
                'message' => 'Failed to send bulk notification',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Send chat notification
     */
    public function sendChatNotification(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'recipient_id' => 'required|exists:users,id',
            'sender_name' => 'required|string|max:255',
            'message' => 'required|string|max:1000',
            'ride_id' => 'required|string',
            'sender_type' => 'required|in:customer,driver',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $recipient = User::find($request->recipient_id);
            
            if (!$recipient || !$recipient->fcm_token) {
                return response()->json([
                    'message' => 'Recipient not found or no FCM token available',
                    'status' => false,
                ], 404);
            }

            $title = "New message from {$request->sender_name}";
            $body = $request->message;
            $data = [
                'type' => 'chat_message',
                'ride_id' => $request->ride_id,
                'sender_name' => $request->sender_name,
                'message' => $request->message,
                'sender_type' => $request->sender_type,
            ];

            $result = $this->sendFcmNotification($recipient->fcm_token, $title, $body, $data);

            if ($result) {
                Log::info('Chat notification sent', [
                    'recipient_id' => $recipient->id,
                    'sender_name' => $request->sender_name,
                    'ride_id' => $request->ride_id,
                ]);

                return response()->json([
                    'message' => 'Chat notification sent successfully',
                    'status' => true,
                ]);
            } else {
                return response()->json([
                    'message' => 'Failed to send chat notification',
                    'status' => false,
                ], 500);
            }
        } catch (\Exception $e) {
            Log::error('Error sending chat notification', [
                'error' => $e->getMessage(),
                'recipient_id' => $request->recipient_id,
            ]);

            return response()->json([
                'message' => 'Failed to send chat notification',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Send ride acceptance notification
     */
    public function sendRideAcceptedNotification(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'customer_id' => 'required|exists:users,id',
            'driver_name' => 'required|string|max:255',
            'ride_id' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $customer = User::find($request->customer_id);
            
            if (!$customer || !$customer->fcm_token) {
                return response()->json([
                    'message' => 'Customer not found or no FCM token available',
                    'status' => false,
                ], 404);
            }

            $title = 'Ride Accepted! 🚗';
            $body = "Driver {$request->driver_name} has accepted your ride request";
            $data = [
                'type' => 'ride_accepted',
                'ride_id' => $request->ride_id,
                'driver_name' => $request->driver_name,
            ];

            $result = $this->sendFcmNotification($customer->fcm_token, $title, $body, $data);

            if ($result) {
                Log::info('Ride acceptance notification sent', [
                    'customer_id' => $customer->id,
                    'driver_name' => $request->driver_name,
                    'ride_id' => $request->ride_id,
                ]);

                return response()->json([
                    'message' => 'Ride acceptance notification sent successfully',
                    'status' => true,
                ]);
            } else {
                return response()->json([
                    'message' => 'Failed to send ride acceptance notification',
                    'status' => false,
                ], 500);
            }
        } catch (\Exception $e) {
            Log::error('Error sending ride acceptance notification', [
                'error' => $e->getMessage(),
                'customer_id' => $request->customer_id,
            ]);

            return response()->json([
                'message' => 'Failed to send ride acceptance notification',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Send ride status notification
     */
    public function sendRideStatusNotification(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'user_id' => 'required|exists:users,id',
            'status' => 'required|string|in:started,completed,cancelled,rejected',
            'ride_id' => 'required|string',
            'driver_name' => 'nullable|string|max:255',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $user = User::find($request->user_id);
            
            if (!$user || !$user->fcm_token) {
                return response()->json([
                    'message' => 'User not found or no FCM token available',
                    'status' => false,
                ], 404);
            }

            $title = 'Ride Update';
            $body = '';

            switch ($request->status) {
                case 'started':
                    $title = 'Ride Started! 🚗';
                    $body = "Your ride with {$request->driver_name} has started";
                    break;
                case 'completed':
                    $title = 'Ride Completed! ✅';
                    $body = 'Your ride has been completed. Rate your experience!';
                    break;
                case 'cancelled':
                    $title = 'Ride Cancelled ❌';
                    $body = 'Your ride has been cancelled';
                    break;
                case 'rejected':
                    $title = 'Ride Request Rejected ❌';
                    $body = 'Your ride request has been rejected by the driver';
                    break;
            }

            $data = [
                'type' => 'ride_status',
                'ride_id' => $request->ride_id,
                'status' => $request->status,
                'driver_name' => $request->driver_name,
            ];

            $result = $this->sendFcmNotification($user->fcm_token, $title, $body, $data);

            if ($result) {
                Log::info('Ride status notification sent', [
                    'user_id' => $user->id,
                    'status' => $request->status,
                    'ride_id' => $request->ride_id,
                ]);

                return response()->json([
                    'message' => 'Ride status notification sent successfully',
                    'status' => true,
                ]);
            } else {
                return response()->json([
                    'message' => 'Failed to send ride status notification',
                    'status' => false,
                ], 500);
            }
        } catch (\Exception $e) {
            Log::error('Error sending ride status notification', [
                'error' => $e->getMessage(),
                'user_id' => $request->user_id,
            ]);

            return response()->json([
                'message' => 'Failed to send ride status notification',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Send FCM notification
     */
    public function sendFcmNotification($token, $title, $body, $data = [])
    {
        if (!$token) {
            Log::warning('FCM token not provided');
            return false;
        }

        try {
            // Use Laravel HTTP client for FCM API
            $serverKey = config('firebase.server_key')
                ?? config('services.fcm.key')
                ?? env('FCM_SERVER_KEY');

            if (!$serverKey) {
                Log::error('FCM server key missing: set firebase.server_key or FCM_SERVER_KEY');
                return false;
            }

            $response = Http::withHeaders([
                'Authorization' => 'key=' . $serverKey,
                'Content-Type' => 'application/json',
            ])->post('https://fcm.googleapis.com/fcm/send', [
                'to' => $token,
                'notification' => [
                    'title' => $title,
                    'body' => $body,
                    'sound' => 'default',
                    'badge' => 1,
                ],
                'data' => $data,
                'priority' => 'high',
                'android' => [
                    'priority' => 'high',
                    'notification' => [
                        'channel_id' => 'speedgo_channel',
                        'sound' => 'notification_sound',
                        'priority' => 'high',
                    ],
                ],
                'apns' => [
                    'payload' => [
                        'aps' => [
                            'sound' => 'notification_sound.aiff',
                            'badge' => 1,
                        ],
                    ],
                ],
            ]);

            if ($response->successful()) {
                Log::info('FCM notification sent successfully', [
                    'token' => $token,
                    'title' => $title,
                    'response' => $response->json(),
                ]);
                return true;
            } else {
                Log::error('FCM notification failed', [
                    'token' => $token,
                    'title' => $title,
                    'status' => $response->status(),
                    'response' => $response->body(),
                ]);
                return false;
            }
        } catch (\Exception $e) {
            Log::error('Error sending FCM notification', [
                'error' => $e->getMessage(),
                'token' => $token,
                'title' => $title,
            ]);
            return false;
        }
    }

    /**
     * Get notification settings for user
     */
    public function getNotificationSettings(Request $request)
    {
        try {
            $user = auth()->user();
            
            return response()->json([
                'status' => true,
                'data' => [
                    'push_notifications' => $user->push_notifications ?? true,
                    'chat_notifications' => $user->chat_notifications ?? true,
                    'ride_notifications' => $user->ride_notifications ?? true,
                    'marketing_notifications' => $user->marketing_notifications ?? false,
                ],
            ]);
        } catch (\Exception $e) {
            Log::error('Error getting notification settings', [
                'error' => $e->getMessage(),
                'user_id' => auth()->id(),
            ]);

            return response()->json([
                'message' => 'Failed to get notification settings',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Update notification settings for user
     */
    public function updateNotificationSettings(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'push_notifications' => 'boolean',
            'chat_notifications' => 'boolean',
            'ride_notifications' => 'boolean',
            'marketing_notifications' => 'boolean',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $user = auth()->user();
            
            $user->update($request->only([
                'push_notifications',
                'chat_notifications',
                'ride_notifications',
                'marketing_notifications',
            ]));

            Log::info('Notification settings updated', [
                'user_id' => $user->id,
                'settings' => $request->all(),
            ]);

            return response()->json([
                'message' => 'Notification settings updated successfully',
                'status' => true,
            ]);
        } catch (\Exception $e) {
            Log::error('Error updating notification settings', [
                'error' => $e->getMessage(),
                'user_id' => auth()->id(),
            ]);

            return response()->json([
                'message' => 'Failed to update notification settings',
                'status' => false,
            ], 500);
        }
    }

    /**
     * Send new ride request notification to driver
     */
    public function sendNewRideRequestNotification($data)
    {
        try {
            $driverId = $data['driver_id'];
            $customerName = $data['customer_name'];
            $pickupLocation = $data['pickup_location'];
            $dropoffLocation = $data['dropoff_location'];
            $rideId = $data['ride_id'];
            $fare = $data['fare'] ?? 'TBD';
            $vehicleType = $data['vehicle_type'] ?? 'standard';

            // Get driver
            $driver = User::find($driverId);
            
            if (!$driver || !$driver->fcm_token) {
                Log::warning('Driver not found or no FCM token available', [
                    'driver_id' => $driverId,
                    'ride_id' => $rideId
                ]);
                return false;
            }

            $title = 'New Ride Request! 🚗';
            $body = "Customer $customerName needs a ride from $pickupLocation to $dropoffLocation";

            $notificationData = [
                'type' => 'new_ride_request',
                'ride_id' => $rideId,
                'customer_name' => $customerName,
                'pickup_location' => $pickupLocation,
                'dropoff_location' => $dropoffLocation,
                'fare' => $fare,
                'vehicle_type' => $vehicleType,
                'action' => 'accept_ride',
            ];

            $result = $this->sendFcmNotification($driver->fcm_token, $title, $body, $notificationData);

            if ($result) {
                Log::info('New ride request notification sent to driver', [
                    'driver_id' => $driverId,
                    'ride_id' => $rideId,
                    'customer_name' => $customerName
                ]);
                return true;
            } else {
                Log::error('Failed to send new ride request notification to driver', [
                    'driver_id' => $driverId,
                    'ride_id' => $rideId
                ]);
                return false;
            }

        } catch (\Exception $e) {
            Log::error('Error sending new ride request notification', [
                'error' => $e->getMessage(),
                'data' => $data
            ]);
            return false;
        }
    }
}
