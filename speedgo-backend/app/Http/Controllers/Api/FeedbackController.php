<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use App\Models\Feedback;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Validator;
use App\Models\Ride;
use App\Models\User;
use App\Http\Controllers\Api\NotificationController;

class FeedbackController extends Controller
{
    public function store(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'ride_id' => 'required|exists:rides,id',
            'rating'  => 'required|numeric|min:1|max:5',
            'comment' => 'nullable|string|max:500',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        $feedback = Feedback::create([
            'user_id' => Auth::id(),
            'ride_id' => $request->ride_id,
            'rating'  => $request->rating,
            'comment' => $request->comment,
        ]);

        // Notify the driver about the feedback if we can resolve driver_id
        try {
            $ride = Ride::find($request->ride_id);
            if ($ride && $ride->driver_id) {
                $driver = User::find($ride->driver_id);
                if ($driver && $driver->fcm_token) {
                    $title = 'You received a new rating ⭐';
                    $body = 'Customer rated you ' . $request->rating . ' stars';
                    $data = [
                        'type' => 'driver_rating',
                        'ride_id' => (string)$request->ride_id,
                        'rating' => (int)$request->rating,
                    ];
                    // Reuse notification controller helper
                    app(NotificationController::class)->sendFcmNotification($driver->fcm_token, $title, $body, $data);
                }
            }
        } catch (\Throwable $e) {
            // swallow but log
            \Log::warning('Rating notification failed: ' . $e->getMessage());
        }

        return response()->json([
            'message' => 'Feedback submitted',
            'feedback' => $feedback
        ]);
    }
}
