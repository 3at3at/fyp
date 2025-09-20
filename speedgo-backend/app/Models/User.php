<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;


class User extends Authenticatable
{
    /** @use HasFactory<\Database\Factories\UserFactory> */
    use HasFactory, Notifiable, HasApiTokens;

    /**
     * The attributes that are mass assignable.
     *
     * @var list<string>
    */      protected $fillable = [
    'name',
    'email',
    'phone',
    'password',
    'role',
    'otp',
    'avatar',
    'latitude',
    'longitude',
    'fcm_token',
    'device_type',
    'push_notifications',
    'chat_notifications',
    'ride_notifications',
    'marketing_notifications',
    'motorcycle_brand',
    'motorcycle_model',
    'motorcycle_color',
    'license_plate',
    'motorcycle_year',
];




    /**
     * The attributes that should be hidden for serialization.
     *
     * @var list<string>
     */
    protected $hidden = [
        'password',
        'remember_token',
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
        ];
    }
}
