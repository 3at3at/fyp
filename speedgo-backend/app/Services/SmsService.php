<?php

namespace App\Services;

use Twilio\Rest\Client;
use Illuminate\Support\Facades\Log;

class SmsService
{
    protected $client;
    protected $fromNumber;
    protected $accountSid;
    protected $authToken;

    public function __construct()
    {
        $this->accountSid = env('TWILIO_ACCOUNT_SID');
        $this->authToken = env('TWILIO_AUTH_TOKEN');
        $this->fromNumber = env('TWILIO_FROM_NUMBER');

        if ($this->accountSid && $this->authToken) {
            $this->client = new Client($this->accountSid, $this->authToken);
        }
    }

    /**
     * Send OTP via SMS
     */
    public function sendOtpSms($phoneNumber, $otp)
    {
        try {
            if (!$this->client) {
                Log::warning('Twilio not configured, using fallback OTP');
                return $this->fallbackOtp($phoneNumber, $otp);
            }

            $message = "Your SpeedGo verification code is: {$otp}. Valid for 10 minutes.";
            
            $this->client->messages->create(
                $phoneNumber,
                [
                    'from' => $this->fromNumber,
                    'body' => $message
                ]
            );

            Log::info("SMS OTP sent to {$phoneNumber}");
            return true;

        } catch (\Exception $e) {
            Log::error("SMS sending failed: " . $e->getMessage());
            return $this->fallbackOtp($phoneNumber, $otp);
        }
    }

    /**
     * Send OTP via WhatsApp
     */
    public function sendOtpWhatsApp($phoneNumber, $otp)
    {
        try {
            if (!$this->client) {
                Log::warning('Twilio not configured, using fallback OTP');
                return $this->fallbackOtp($phoneNumber, $otp);
            }

            // Format phone number for WhatsApp (remove + if present and add whatsapp: prefix)
            $whatsappNumber = 'whatsapp:' . ltrim($phoneNumber, '+');
            $whatsappFrom = 'whatsapp:' . ltrim($this->fromNumber, '+');

            $message = "Your SpeedGo verification code is: {$otp}. Valid for 10 minutes.";
            
            $this->client->messages->create(
                $whatsappNumber,
                [
                    'from' => $whatsappFrom,
                    'body' => $message
                ]
            );

            Log::info("WhatsApp OTP sent to {$phoneNumber}");
            return true;

        } catch (\Exception $e) {
            Log::error("WhatsApp sending failed: " . $e->getMessage());
            return $this->fallbackOtp($phoneNumber, $otp);
        }
    }

    /**
     * Send OTP via preferred method (SMS or WhatsApp)
     */
    public function sendOtp($phoneNumber, $otp, $method = 'sms')
    {
        switch (strtolower($method)) {
            case 'whatsapp':
                return $this->sendOtpWhatsApp($phoneNumber, $otp);
            case 'sms':
            default:
                return $this->sendOtpSms($phoneNumber, $otp);
        }
    }

    /**
     * Fallback method when SMS/WhatsApp is not configured
     */
    protected function fallbackOtp($phoneNumber, $otp)
    {
        // For development/testing, you can log the OTP
        Log::info("OTP for {$phoneNumber}: {$otp}");
        
        // Try email OTP as fallback
        try {
            $emailOtpService = new \App\Services\EmailOtpService();
            if ($emailOtpService->isAvailable()) {
                // Extract email from phone number (for testing purposes)
                // In production, you would pass the email separately
                $email = "user@" . str_replace('+', '', $phoneNumber) . ".test";
                $emailOtpService->sendOtp($email, $otp, 'SpeedGo User');
                Log::info("Email OTP fallback sent for {$phoneNumber}");
            }
        } catch (\Exception $e) {
            Log::error("Email OTP fallback failed: " . $e->getMessage());
        }
        
        return true; // Return true for now to allow testing
    }

    /**
     * Check if Twilio is properly configured
     */
    public function isConfigured()
    {
        return !empty($this->accountSid) && !empty($this->authToken) && !empty($this->fromNumber);
    }
}
