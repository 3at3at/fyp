<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Validator;
use Kreait\Firebase\Contract\Messaging as FirebaseMessaging;

class NotificationV1Controller extends Controller
{
    protected FirebaseMessaging $messaging;

    public function __construct(FirebaseMessaging $messaging)
    {
        $this->messaging = $messaging;
    }

    /**
     * Send a simple notification to a device token using HTTP v1.
     */
    public function sendToToken(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'token' => 'required|string',
            'title' => 'required|string|max:255',
            'body'  => 'required|string|max:1000',
            'data'  => 'sometimes|array',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        try {
            $message = [
                'token' => $request->token,
                'notification' => [
                    'title' => $request->title,
                    'body'  => $request->body,
                ],
                'data' => collect($request->input('data', []))
                    ->map(fn ($v) => is_scalar($v) ? (string) $v : json_encode($v))
                    ->all(),
            ];

            $this->messaging->send($message);

            Log::info('FCM v1 notification sent', [
                'to' => $request->token,
                'title' => $request->title,
            ]);

            return response()->json([
                'status' => true,
                'message' => 'Notification sent',
            ]);
        } catch (\Throwable $e) {
            Log::error('FCM v1 send failed', [
                'error' => $e->getMessage(),
            ]);
            return response()->json([
                'status' => false,
                'message' => 'Failed to send notification',
                'error' => $e->getMessage(),
            ], 500);
        }
    }
}


