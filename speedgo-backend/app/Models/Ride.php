<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Ride extends Model
{
    use HasFactory;

    protected $fillable = [
        'customer_id',
        'driver_id',
        'pickup_location',
        'dropoff_location',
        'scheduled_at',
        'vehicle_type',
        'payment_method',
        'stops',
        'pickup_latitude',
        'pickup_longitude',
        'destination_latitude',
        'destination_longitude',
        'pickup_address',
        'destination_address',
        'estimated_distance',
        'estimated_duration',
        'status',
        'accepted_at',
        'started_at',
        'completed_at',
        'ai_fare',
        'base_fare',
        'final_fare',
        'fare_factors',
        'fare_confidence',
        'fare_calculated_at'
    ];

    protected $casts = [
        'stops' => 'array',
        'scheduled_at' => 'datetime',
        'pickup_latitude' => 'decimal:8',
        'pickup_longitude' => 'decimal:8',
        'destination_latitude' => 'decimal:8',
        'destination_longitude' => 'decimal:8',
        'accepted_at' => 'datetime',
        'started_at' => 'datetime',
        'completed_at' => 'datetime',
        'ai_fare' => 'float',
        'base_fare' => 'float',
        'final_fare' => 'float',
        'fare_factors' => 'array',
        'fare_confidence' => 'float',
        'fare_calculated_at' => 'datetime'
    ];

    public function customer()
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function user()
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function driver()
    {
        return $this->belongsTo(User::class, 'driver_id');
    }

    public function driverLocation()
    {
        return $this->hasOne(DriverLocation::class, 'driver_id', 'driver_id');
    }

    /**
     * Get current ETA for this ride
     */
    public function getCurrentETA()
    {
        if (!$this->driver_id || !$this->driverLocation) {
            return null;
        }

        $distance = DriverLocation::calculateDistance(
            $this->driverLocation->latitude,
            $this->driverLocation->longitude,
            $this->pickup_latitude,
            $this->pickup_longitude
        );

        return DriverLocation::calculateETA($distance);
    }

    /**
     * Get current distance for this ride
     */
    public function getCurrentDistance()
    {
        if (!$this->driver_id || !$this->driverLocation) {
            return null;
        }

        return DriverLocation::calculateDistance(
            $this->driverLocation->latitude,
            $this->driverLocation->longitude,
            $this->pickup_latitude,
            $this->pickup_longitude
        );
    }
}
