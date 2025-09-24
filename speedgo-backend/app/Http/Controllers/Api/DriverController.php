<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Str;

class DriverController extends Controller
{
    public function getProfile(Request $request)
    {
        $user = Auth::user();
        $avatarUrl = null;
        if (!empty($user->avatar)) {
            if (Str::startsWith($user->avatar, ['http://','https://'])) {
                $avatarUrl = $user->avatar;
            } else {
                $avatarUrl = url('api/avatars/'.basename($user->avatar));
            }
        }
        return response()->json([
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'phone' => $user->phone,
            'avatar' => $avatarUrl,
            'created_at' => $user->created_at,
        ]);
    }

    public function updateProfile(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'required|string|max:255',
            'email' => 'nullable|email|max:255|unique:users,email,' . Auth::id(),
        ]);

        if ($validator->fails()) {
            return response()->json([
                'message' => 'Validation failed',
                'errors' => $validator->errors()
            ], 422);
        }

        $user = Auth::user();
        $user->name = $request->name;
        if ($request->has('email')) {
            $user->email = $request->email;
        }
        $user->save();

        $avatarUrl = null;
        if (!empty($user->avatar)) {
            if (Str::startsWith($user->avatar, ['http://','https://'])) {
                $avatarUrl = $user->avatar;
            } else {
                $avatarUrl = url('api/avatars/'.basename($user->avatar));
            }
        }

        return response()->json([
            'message' => 'Profile updated successfully',
            'driver' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'avatar' => $avatarUrl,
            ]
        ]);
    }

    public function uploadAvatar(Request $request)
    {
        $request->validate([
            'avatar' => 'required|image|mimes:jpg,jpeg,png|max:5120',
        ]);

        $user = Auth::user();

        $publicAvatars = public_path('avatars');
        if (!File::exists($publicAvatars)) {
            File::makeDirectory($publicAvatars, 0755, true);
        }

        $file = $request->file('avatar');
        $ext = $file->getClientOriginalExtension();
        $filename = Str::random(40).'.'.$ext;
        $file->move($publicAvatars, $filename);

        $relativePath = 'avatars/'.$filename;
        $user->avatar = $relativePath;
        $user->save();

        return response()->json([
            'message' => 'Avatar updated successfully',
            'avatar' => url('api/avatars/'.$filename),
        ]);
    }
}


