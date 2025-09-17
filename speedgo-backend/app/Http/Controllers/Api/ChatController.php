<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use App\Models\ChatMessage;
use App\Models\Ride;
use App\Models\User;
use Illuminate\Support\Facades\Http;

class ChatController extends Controller
{
    /**
     * Get messages for a specific ride
     */
    public function getMessages($rideId)
    {
        try {
            $messages = ChatMessage::where('ride_id', $rideId)
                ->orderBy('created_at', 'asc')
                ->get();

            return response()->json($messages);
        } catch (\Exception $e) {
            return response()->json(['error' => 'Failed to load messages: ' . $e->getMessage()], 500);
        }
    }

    /**
     * Send a new message
     */
    public function sendMessage(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'ride_id' => 'required|string',
            'sender_id' => 'required|string',
            'sender_name' => 'required|string',
            'sender_type' => 'required|in:driver,customer',
            'message' => 'required|string|max:1000',
            'timestamp' => 'nullable|string', // Allow device timestamp
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            // Use device timestamp if provided, otherwise use server time
            $timestamp = $request->timestamp ? \Carbon\Carbon::parse($request->timestamp) : now();
            
            // Create the message without strict ride validation for now
            $message = ChatMessage::create([
                'ride_id' => $request->ride_id,
                'sender_id' => $request->sender_id,
                'sender_name' => $request->sender_name,
                'sender_type' => $request->sender_type,
                'message' => $request->message,
                'is_read' => false,
                'created_at' => $timestamp, // Use device timestamp
                'updated_at' => $timestamp, // Use device timestamp
            ]);

            // Log the message for debugging
            \Log::info('Chat message created', [
                'ride_id' => $message->ride_id,
                'sender' => $message->sender_name,
                'message' => $message->message,
                'timestamp' => $message->created_at,
                'device_timestamp' => $request->timestamp,
            ]);

            // Send instant push notification to the recipient (via FCM)
            try {
                $ride = Ride::find($request->ride_id);
                if ($ride) {
                    // Determine recipient based on sender type
                    $recipientUserId = null;
                    if ($request->sender_type === 'driver') {
                        $recipientUserId = $ride->customer_id;
                    } elseif ($request->sender_type === 'customer') {
                        $recipientUserId = $ride->driver_id;
                    }

                    if ($recipientUserId) {
                        $recipient = User::find($recipientUserId);
                        if ($recipient && !empty($recipient->fcm_token)) {
                            $serverKey = config('firebase.server_key');
                            if (!empty($serverKey)) {
                                // Legacy API
                                $payload = [
                                    'to' => $recipient->fcm_token,
                                    'notification' => [
                                        'title' => 'New message from ' . $request->sender_name,
                                        'body' => $request->message,
                                        'sound' => 'default',
                                        'badge' => 1,
                                    ],
                                    'data' => [
                                        'type' => 'chat_message',
                                        'ride_id' => (string) $request->ride_id,
                                        'sender_name' => $request->sender_name,
                                        'message' => $request->message,
                                        'sender_type' => $request->sender_type,
                                    ],
                                    'priority' => 'high',
                                ];

                                $response = Http::withHeaders([
                                    'Authorization' => 'key=' . $serverKey,
                                    'Content-Type' => 'application/json',
                                ])->post('https://fcm.googleapis.com/fcm/send', $payload);

                                \Log::info('Chat FCM send attempt (legacy)', [
                                    'status' => $response->status(),
                                    'recipient_id' => $recipient->id,
                                ]);
                            } else {
                                // HTTP v1 fallback using service account
                                $saPath = config('firebase.credentials', storage_path('app/firebase-service-account.json'));
                                if (file_exists($saPath)) {
                                    $sa = json_decode(file_get_contents($saPath), true);
                                    $projectId = $sa['project_id'] ?? null;
                                    $clientEmail = $sa['client_email'] ?? null;
                                    $privateKey = $sa['private_key'] ?? null;

                                    if ($projectId && $clientEmail && $privateKey) {
                                        // Build JWT for OAuth2
                                        $header = base64_encode(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
                                        $now = time();
                                        $claimSet = base64_encode(json_encode([
                                            'iss' => $clientEmail,
                                            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
                                            'aud' => 'https://oauth2.googleapis.com/token',
                                            'iat' => $now,
                                            'exp' => $now + 3600,
                                        ]));

                                        // Base64 URL-safe encoding
                                        $b64url = function ($s) {
                                            return rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
                                        };
                                        $jwtHeader = $b64url(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
                                        $jwtClaims = $b64url(json_encode([
                                            'iss' => $clientEmail,
                                            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
                                            'aud' => 'https://oauth2.googleapis.com/token',
                                            'iat' => $now,
                                            'exp' => $now + 3600,
                                        ]));
                                        $unsigned = $jwtHeader . '.' . $jwtClaims;
                                        openssl_sign($unsigned, $signature, openssl_pkey_get_private($privateKey), 'sha256WithRSAEncryption');
                                        $jwt = $unsigned . '.' . $b64url($signature);

                                        $tokenResp = Http::asForm()->post('https://oauth2.googleapis.com/token', [
                                            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                                            'assertion' => $jwt,
                                        ]);

                                        if ($tokenResp->successful()) {
                                            $accessToken = $tokenResp->json('access_token');
                                            $v1Payload = [
                                                'message' => [
                                                    'token' => $recipient->fcm_token,
                                                    'notification' => [
                                                        'title' => 'New message from ' . $request->sender_name,
                                                        'body' => $request->message,
                                                    ],
                                                    'data' => [
                                                        'type' => 'chat_message',
                                                        'ride_id' => (string) $request->ride_id,
                                                        'sender_name' => $request->sender_name,
                                                        'message' => $request->message,
                                                        'sender_type' => $request->sender_type,
                                                    ],
                                                ],
                                            ];

                                            $v1Url = 'https://fcm.googleapis.com/v1/projects/' . $projectId . '/messages:send';
                                            $v1Resp = Http::withToken($accessToken)->post($v1Url, $v1Payload);
                                            \Log::info('Chat FCM send attempt (v1)', [
                                                'status' => $v1Resp->status(),
                                                'body' => $v1Resp->body(),
                                            ]);
                                        } else {
                                            \Log::error('Failed to obtain Google access token for FCM v1', [
                                                'body' => $tokenResp->body(),
                                            ]);
                                        }
                                    } else {
                                        \Log::error('Invalid service account JSON for FCM v1.');
                                    }
                                } else {
                                    \Log::warning('Service account file not found for FCM v1.');
                                }
                            }
                        } else {
                            \Log::info('Recipient has no FCM token; skipping chat push', [
                                'recipient_id' => $recipientUserId,
                            ]);
                        }
                    }
                }
            } catch (\Exception $pushEx) {
                \Log::error('Chat push notification failed', [
                    'error' => $pushEx->getMessage(),
                ]);
            }

            return response()->json($message, 201);
        } catch (\Exception $e) {
            \Log::error('Failed to send chat message', [
                'error' => $e->getMessage(),
                'request' => $request->all(),
            ]);
            return response()->json(['error' => 'Failed to send message: ' . $e->getMessage()], 500);
        }
    }

    /**
     * Mark messages as read for a user
     */
    public function markAsRead(Request $request, $rideId)
    {
        $validator = Validator::make($request->all(), [
            'user_id' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            ChatMessage::where('ride_id', $rideId)
                ->where('sender_id', '!=', $request->user_id)
                ->update(['is_read' => true]);

            return response()->json(['message' => 'Messages marked as read']);
        } catch (\Exception $e) {
            return response()->json(['error' => 'Failed to mark messages as read: ' . $e->getMessage()], 500);
        }
    }

    /**
     * Get unread message count for a user
     */
    public function getUnreadCount($rideId, $userId)
    {
        try {
            $count = ChatMessage::where('ride_id', $rideId)
                ->where('sender_id', '!=', $userId)
                ->where('is_read', false)
                ->count();

            return response()->json(['count' => $count]);
        } catch (\Exception $e) {
            return response()->json(['error' => 'Failed to get unread count: ' . $e->getMessage()], 500);
        }
    }

    /**
     * Clear all chat messages (for testing/debugging)
     */
    public function clearAllMessages()
    {
        try {
            $count = ChatMessage::count();
            ChatMessage::truncate();
            
            \Log::info('All chat messages cleared', [
                'messages_cleared' => $count,
            ]);
            
            return response()->json([
                'message' => 'All chat messages cleared',
                'messages_cleared' => $count,
            ]);
        } catch (\Exception $e) {
            \Log::error('Failed to clear chat messages', [
                'error' => $e->getMessage(),
            ]);
            return response()->json(['error' => 'Failed to clear messages: ' . $e->getMessage()], 500);
        }
    }

    // REMOVED: Complex notification system - using simple polling instead
}
