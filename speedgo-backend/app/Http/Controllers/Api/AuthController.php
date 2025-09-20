<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\SmsService;

use Illuminate\Http\Request;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\DB;
class AuthController extends Controller
{    public function register(Request $request)
    {
        try {
            // Check if phone number already exists as a customer
            $existingCustomer = User::where('phone', $request->phone)->where('role', 'customer')->first();
            if ($existingCustomer) {
                return response()->json([
                    'status' => false,
                    'message' => 'This phone number is already registered as a customer',
                    'errors' => ['phone' => ['This phone number is already registered as a customer']]
                ], 422);
            }

            // Check if phone exists as driver
            $existingDriver = User::where('phone', $request->phone)->where('role', 'driver')->first();
            
            // Create validation rules
            $validationRules = [
                'name'     => 'required|string|max:255',
                'password' => 'required|min:6',
                'phone'    => 'required|regex:/^[0-9]{8}$/'
            ];

            // If phone exists as driver, don't validate email uniqueness
            if ($existingDriver) {
                $validationRules['email'] = 'required|email';
            } else {
                $validationRules['email'] = 'required|email|unique:users,email';
            }

            $validator = Validator::make($request->all(), $validationRules, [
                'phone.regex' => 'Phone number must be 8 digits (e.g., 81338640)',
            ]);

            if ($validator->fails()) {
                return response()->json([
                    'status' => false,
                    'message' => 'Validation failed',
                    'errors' => $validator->errors()
                ], 422);
            }

            // Generate OTP
            $otp = rand(1000, 9999);
            
            // Create new customer account
            $user = User::create([
                'name'     => $request->name,
                'email'    => $request->email,
                'phone'    => $request->phone,
                'password' => Hash::make($request->password),
                'role'     => 'customer',
                'otp'      => $otp,
            ]);

            // Send OTP via Email (instead of SMS for trial account)
            $emailOtpService = new \App\Services\EmailOtpService();
            $emailOtpService->sendOtp($request->email, $otp, $request->name);
            
            // Also try SMS as backup (will work for verified numbers only)
            $smsService = new SmsService();
            $phoneWithCountryCode = '+961' . $request->phone;
            $smsService->sendOtp($phoneWithCountryCode, $otp, 'sms');

            return response()->json([
                'status' => true,
                'message' => 'User registered. OTP sent via email.',
                'user' => $user
            ], 201);

        } catch (\Exception $e) {
            return response()->json([
                'status' => false,
                'message' => 'Something went wrong!',
                'error' => $e->getMessage()
            ], 500);
        }
    }



    public function verifyOtp(Request $request)
    {
        try {
            $request->validate([
                'phone' => 'required',
                'otp'   => 'required',
            ]);
            
            // Find the most recent user with this phone number (for OTP verification)
            $user = User::where('phone', $request->phone)
                        ->orderBy('created_at', 'desc')
                        ->first();

            if (!$user) {
                return response()->json(['status' => false, 'message' => 'User not found'], 404);
            }

            if ($user->otp != $request->otp) {
                return response()->json(['status' => false, 'message' => 'Invalid OTP'], 401);
            }

            // ✅ clear OTP
            $user->otp = null;
            $user->save();

            // ✅ generate token
            $token = $user->createToken('customer-token')->plainTextToken;

            return response()->json([
                'status'  => true,
                'message' => 'OTP verified',
                'token'   => $token,
                'user'    => $user,
            ]);
        } catch (\Exception $e) {
            Log::error('OTP Verification failed: ' . $e->getMessage());
            return response()->json(['message' => 'Server error', 'error' => $e->getMessage()], 500);
        }
    }

public function login(Request $request)
{
    $request->validate([
        'phone' => 'required',
        'password' => 'required',
    ]);

    $user = User::where('phone', $request->phone)->first();

    if (!$user || !Hash::check($request->password, $user->password)) {
        return response()->json(['status' => false, 'message' => 'Invalid credentials'], 401);
    }

    //if ($user->otp !== null) {
        //return response()->json(['status' => false, 'message' => 'Please verify your phone number first'], 403);
   // }

    $token = $user->createToken('customer-token')->plainTextToken;

    return response()->json([
        'status' => true,
        'message' => 'Login successful',
        'token' => $token,
        'user' => $user,
    ]);
}

public function customerLogin(Request $request)
{
    $request->validate([
        'phone' => 'required',
        'password' => 'required',
    ]);

    // Find the most recent customer account with this phone number
    $user = User::where('phone', $request->phone)
                ->where('role', 'customer')
                ->orderBy('created_at', 'desc')
                ->first();

    if (!$user || !Hash::check($request->password, $user->password)) {
        return response()->json(['status' => false, 'message' => 'Invalid credentials'], 401);
    }

    $token = $user->createToken('customer-token')->plainTextToken;

    return response()->json([
        'status' => true,
        'message' => 'Customer login successful',
        'token' => $token,
        'user' => $user,
    ]);
}

public function driverLogin(Request $request)
{
    $request->validate([
        'phone' => 'required',
        'password' => 'required',
    ]);

    // Find the most recent driver account with this phone number
    $user = User::where('phone', $request->phone)
                ->where('role', 'driver')
                ->orderBy('created_at', 'desc')
                ->first();

    if (!$user || !Hash::check($request->password, $user->password)) {
        return response()->json(['status' => false, 'message' => 'Invalid credentials'], 401);
    }

    $token = $user->createToken('driver-token')->plainTextToken;

    return response()->json([
        'status' => true,
        'message' => 'Driver login successful',
        'token' => $token,
        'user' => $user,
    ]);
}


    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['message' => 'Logged out']);
    }

    /**
     * Resend OTP to user's phone number
     */
    public function resendOtp(Request $request)
    {
        try {
            $request->validate([
                'phone' => 'required|regex:/^[0-9]{8}$/',
            ]);

            // Find the most recent user with this phone number
            $user = User::where('phone', $request->phone)
                        ->orderBy('created_at', 'desc')
                        ->first();

            if (!$user) {
                return response()->json([
                    'status' => false,
                    'message' => 'User not found'
                ], 404);
            }

            // Generate new OTP
            $newOtp = rand(1000, 9999);
            $user->otp = $newOtp;
            $user->save();

            // Send new OTP via Email (primary method for trial account)
            $emailOtpService = new \App\Services\EmailOtpService();
            $emailOtpService->sendOtp($user->email, $newOtp, $user->name);
            
            // Also try SMS as backup (will work for verified numbers only)
            $smsService = new SmsService();
            $phoneWithCountryCode = '+961' . $request->phone;
            $smsService->sendOtp($phoneWithCountryCode, $newOtp, 'sms');

            return response()->json([
                'status' => true,
                'message' => 'New OTP sent via email',
                'user' => $user
            ]);

        } catch (\Exception $e) {
            Log::error('Resend OTP failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Failed to resend OTP',
                'error' => $e->getMessage()
            ], 500);
        }
    }

    /**
     * Manually verify user (for trial account limitations)
     */
    public function manualVerify(Request $request)
    {
        try {
            $request->validate([
                'phone' => 'required',
                'admin_code' => 'required|in:SPEEDGO2024', // Simple admin code
            ]);
            
            $user = User::where('phone', $request->phone)
                        ->where('otp', '!=', null)
                        ->orderBy('created_at', 'desc')
                        ->first();

            if (!$user) {
                return response()->json([
                    'status' => false, 
                    'message' => 'User not found or already verified'
                ], 404);
            }

            // Clear OTP and mark as verified
            $user->otp = null;
            $user->save();

            // Generate token
            $token = $user->createToken('customer-token')->plainTextToken;

            return response()->json([
                'status' => true,
                'message' => 'User manually verified successfully',
                'token' => $token,
                'user' => $user,
            ]);

        } catch (\Exception $e) {
            Log::error('Manual verification failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Manual verification failed',
                'error' => $e->getMessage()
            ], 500);
        }
    }

    public function logoutAll(Request $request)
    {
        try {
            $user = $request->user();
            if (method_exists($user, 'tokens')) {
                $user->tokens()->delete();
            }
            return response()->json(['message' => 'Logged out from all devices']);
        } catch (\Exception $e) {
            Log::error('Logout all failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Failed to logout from all devices',
            ], 500);
        }
    }

    /**
     * Send password reset code to user's email
     */
    public function forgotPassword(Request $request)
    {
        try {
            $request->validate([
                'email' => 'required|email',
            ]);

            $user = User::where('email', $request->email)
                        ->orderBy('created_at', 'desc')
                        ->first();

            if (!$user) {
                return response()->json([
                    'status' => false,
                    'message' => 'User not found'
                ], 404);
            }

            $resetCode = rand(1000, 9999);
            $user->otp = $resetCode;
            $user->save();

            $emailOtpService = new \App\Services\EmailOtpService();
            $emailOtpService->sendOtp($user->email, $resetCode, $user->name ?? 'User');

            return response()->json([
                'status' => true,
                'message' => 'Password reset code sent to your email',
            ]);
        } catch (\Exception $e) {
            Log::error('Forgot password failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Server error',
                'error' => $e->getMessage(),
            ], 500);
        }
    }

    /**
     * Reset password using email + code
     */
    public function resetPassword(Request $request)
    {
        try {
            $request->validate([
                'email' => 'required|email',
                'code' => 'required',
                'password' => 'required|min:6|confirmed',
            ]);

            $user = User::where('email', $request->email)
                        ->orderBy('created_at', 'desc')
                        ->first();

            if (!$user) {
                return response()->json([
                    'status' => false,
                    'message' => 'User not found'
                ], 404);
            }

            if ($user->otp != $request->code) {
                return response()->json([
                    'status' => false,
                    'message' => 'Invalid or expired code'
                ], 401);
            }

            $user->password = Hash::make($request->password);
            $user->otp = null;
            $user->save();

            return response()->json([
                'status' => true,
                'message' => 'Password has been reset successfully',
            ]);
        } catch (\Exception $e) {
            Log::error('Reset password failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Server error',
                'error' => $e->getMessage(),
            ], 500);
        }
    }

    /**
     * Send password reset code by phone (uses registered email)
     */
    public function forgotPasswordByPhone(Request $request)
    {
        try {
            $request->validate([
                'phone' => 'required',
            ]);

            $user = User::where('phone', $request->phone)
                        ->where('role', 'customer')
                        ->orderBy('created_at', 'desc')
                        ->first();

            if (!$user) {
                return response()->json([
                    'status' => false,
                    'message' => 'User not found'
                ], 404);
            }

            if (!$user->email) {
                return response()->json([
                    'status' => false,
                    'message' => 'No email registered for this account'
                ], 400);
            }

            $resetCode = rand(1000, 9999);
            $user->otp = $resetCode;
            $user->save();

            $emailOtpService = new \App\Services\EmailOtpService();
            $emailOtpService->sendOtp($user->email, $resetCode, $user->name ?? 'User');

            return response()->json([
                'status' => true,
                'message' => 'Password reset code sent to your registered email',
                'email' => $user->email,
            ]);
        } catch (\Exception $e) {
            Log::error('Forgot password by phone failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Server error',
                'error' => $e->getMessage(),
            ], 500);
        }
    }

    /**
     * Verify reset code without changing password
     */
    public function verifyResetCode(Request $request)
    {
        try {
            $request->validate([
                'email' => 'required|email',
                'code' => 'required',
            ]);

            $user = User::where('email', $request->email)
                        ->orderBy('created_at', 'desc')
                        ->first();

            if (!$user) {
                return response()->json([
                    'status' => false,
                    'message' => 'User not found'
                ], 404);
            }

            if ($user->otp != $request->code) {
                return response()->json([
                    'status' => false,
                    'message' => 'Invalid or expired code'
                ], 401);
            }

            return response()->json([
                'status' => true,
                'message' => 'Code verified',
            ]);
        } catch (\Exception $e) {
            Log::error('Verify reset code failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Server error',
                'error' => $e->getMessage(),
            ], 500);
        }
    }
}
