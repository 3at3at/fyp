<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class DriverLocation extends Model
{
    use HasFactory;

    protected $fillable = [
        'driver_id',
        'latitude',
        'longitude',
        'speed',
        'status',
        'last_updated'
    ];

    protected $casts = [
        'last_updated' => 'datetime',
        'latitude' => 'decimal:8',
        'longitude' => 'decimal:8',
        'speed' => 'decimal:2'
    ];

    public function driver()
    {
        return $this->belongsTo(User::class, 'driver_id');
    }

    /**
     * Calculate distance between two points using Haversine formula
     */
    public static function calculateDistance($lat1, $lon1, $lat2, $lon2)
    {
        $earthRadius = 6371000; // Earth's radius in meters

        $latDelta = deg2rad($lat2 - $lat1);
        $lonDelta = deg2rad($lon2 - $lon1);

        $a = sin($latDelta / 2) * sin($latDelta / 2) +
             cos(deg2rad($lat1)) * cos(deg2rad($lat2)) *
             sin($lonDelta / 2) * sin($lonDelta / 2);
        
        $c = 2 * atan2(sqrt($a), sqrt(1 - $a));
        
        return $earthRadius * $c; // Distance in meters
    }

    /**
     * Calculate ETA based on distance and average speed
     */
    public static function calculateETA($distance, $averageSpeed = 30)
    {
        // distance in meters, averageSpeed in km/h
        $distanceKm = $distance / 1000;
        $etaHours = $distanceKm / $averageSpeed;
        $etaMinutes = $etaHours * 60;
        
        return round($etaMinutes); // Return minutes
    }
}
