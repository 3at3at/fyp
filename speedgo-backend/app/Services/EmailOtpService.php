<?php

namespace App\Services;

use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Log;

class EmailOtpService
{
    /**
     * Send OTP via Email
     */
    public function sendOtp($email, $otp, $name = 'User')
    {
        try {
            $subject = 'SpeedGo Verification Code';
            $message = "Hello {$name},\n\n";
            $message .= "Your SpeedGo verification code is: {$otp}\n";
            $message .= "This code is valid for 10 minutes.\n\n";
            $message .= "If you didn't request this code, please ignore this email.\n\n";
            $message .= "Best regards,\nSpeedGo Team";

            // Send actual email using Laravel Mail
            Mail::raw($message, function($msg) use ($email, $subject) {
                $msg->to($email)->subject($subject);
            });

            Log::info("Email OTP sent to {$email}: {$otp}");
            return true;

        } catch (\Exception $e) {
            Log::error("Email OTP sending failed: " . $e->getMessage());
            
            // Fallback: just log the OTP for development
            Log::info("OTP for {$email}: {$otp} (Email failed, but OTP is: {$otp})");
            return false;
        }
    }

    /**
     * Check if email OTP is available
     */
    public function isAvailable()
    {
        return true;
    }
}
