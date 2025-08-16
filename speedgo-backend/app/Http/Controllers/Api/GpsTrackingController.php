<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\DriverLocation;
use App\Models\Ride;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

class GpsTrackingController extends Controller
{
    /**
     * Update driver's current location
     */
    public function updateDriverLocation(Request $request)
    {
        try {
            $request->validate([
                'latitude' => 'required|numeric|between:-90,90',
                'longitude' => 'required|numeric|between:-180,180',
                'speed' => 'nullable|numeric|min:0',
                'status' => 'nullable|string|in:available,busy,offline',
                'source' => 'nullable|string|in:gps_auto,manual'
            ]);

            $driver = $request->user();
            
            // Check if user is a driver
            if ($driver->role !== 'driver') {
                return response()->json([
                    'status' => false,
                    'message' => 'Only drivers can update location'
                ], 403);
            }

            // Update or create driver location
            DriverLocation::updateOrCreate(
                ['driver_id' => $driver->id],
                [
                    'latitude' => $request->latitude,
                    'longitude' => $request->longitude,
                    'speed' => $request->speed,
                    'status' => $request->status ?? 'available',
                    'last_updated' => now(),
                    'source' => $request->source ?? 'manual' // Track the source
                ]
            );

            Log::info("Driver location updated", [
                'driver_id' => $driver->id,
                'latitude' => $request->latitude,
                'longitude' => $request->longitude,
                'speed' => $request->speed
            ]);

            return response()->json([
                'status' => true,
                'message' => 'Location updated successfully'
            ]);

        } catch (\Exception $e) {
            Log::error('Driver location update failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Failed to update location',
                'error' => $e->getMessage()
            ], 500);
        }
    }

    /**
     * Get driver's current location
     */
    public function getDriverLocation(Request $request, $driverId)
    {
        try {
            // Get the most recent location for this driver, regardless of time
            $driverLocation = DriverLocation::where('driver_id', $driverId)
                ->orderBy('last_updated', 'desc')
                ->first();

            if (!$driverLocation) {
                return response()->json([
                    'status' => false,
                    'message' => 'Driver location not available'
                ], 404);
            }

            // Check if the location is recent enough (within 2 hours for testing)
            $timeDiff = now()->diffInMinutes($driverLocation->last_updated);
            if ($timeDiff > 120) { // 2 hours
                Log::warning("Driver location is old", [
                    'driver_id' => $driverId,
                    'last_updated' => $driverLocation->last_updated,
                    'time_diff_minutes' => $timeDiff
                ]);
            }

            return response()->json([
                'status' => true,
                'data' => [
                    'latitude' => $driverLocation->latitude,
                    'longitude' => $driverLocation->longitude,
                    'speed' => $driverLocation->speed,
                    'status' => $driverLocation->status,
                    'last_updated' => $driverLocation->last_updated
                ]
            ]);

        } catch (\Exception $e) {
            Log::error('Get driver location failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Failed to get driver location',
                'error' => $e->getMessage()
            ], 500);
        }
    }

    /**
     * Get ETA for a ride
     */
    public function getRideETA(Request $request, $rideId)
    {
        try {
            $ride = Ride::with('driverLocation')->find($rideId);
            
            if (!$ride) {
                return response()->json([
                    'status' => false,
                    'message' => 'Ride not found'
                ], 404);
            }

            // Check if user is authorized to view this ride
            $user = $request->user();
            if ($ride->customer_id !== $user->id && $ride->driver_id !== $user->id) {
                return response()->json([
                    'status' => false,
                    'message' => 'Unauthorized'
                ], 403);
            }

            $eta = $ride->getCurrentETA();
            $distance = $ride->getCurrentDistance();

            return response()->json([
                'status' => true,
                'data' => [
                    'ride_id' => $ride->id,
                    'eta_minutes' => $eta,
                    'distance_meters' => $distance,
                    'driver_location' => $ride->driverLocation ? [
                        'latitude' => $ride->driverLocation->latitude,
                        'longitude' => $ride->driverLocation->longitude,
                        'last_updated' => $ride->driverLocation->last_updated
                    ] : null,
                    'pickup_location' => [
                        'latitude' => $ride->pickup_latitude,
                        'longitude' => $ride->pickup_longitude
                    ]
                ]
            ]);

        } catch (\Exception $e) {
            Log::error('Get ride ETA failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Failed to get ETA',
                'error' => $e->getMessage()
            ], 500);
        }
    }

    /**
     * Get nearby available drivers
     */
    public function getNearbyDrivers(Request $request)
    {
        try {
            $request->validate([
                'latitude' => 'required|numeric|between:-90,90',
                'longitude' => 'required|numeric|between:-180,180',
                'radius_km' => 'nullable|numeric|min:0.1|max:50'
            ]);

            $radius = $request->radius_km ?? 5; // Default 5km radius
            $radiusMeters = $radius * 1000;

            // Get available drivers within radius (removed time restriction for testing)
            $nearbyDrivers = DriverLocation::where('status', 'available')
                ->get()
                ->filter(function ($driverLocation) use ($request, $radiusMeters) {
                    $distance = DriverLocation::calculateDistance(
                        $request->latitude,
                        $request->longitude,
                        $driverLocation->latitude,
                        $driverLocation->longitude
                    );
                    
                    return $distance <= $radiusMeters;
                })
                ->map(function ($driverLocation) use ($request) {
                    $distance = DriverLocation::calculateDistance(
                        $request->latitude,
                        $request->longitude,
                        $driverLocation->latitude,
                        $driverLocation->longitude
                    );
                    
                    $eta = DriverLocation::calculateETA($distance);
                    
                    return [
                        'driver_id' => $driverLocation->driver_id,
                        'driver_name' => $driverLocation->driver->name,
                        'latitude' => $driverLocation->latitude,
                        'longitude' => $driverLocation->longitude,
                        'distance_meters' => round($distance),
                        'eta_minutes' => $eta,
                        'last_updated' => $driverLocation->last_updated
                    ];
                })
                ->sortBy('distance_meters')
                ->values();

            return response()->json([
                'status' => true,
                'data' => [
                    'drivers' => $nearbyDrivers,
                    'count' => $nearbyDrivers->count(),
                    'search_radius_km' => $radius
                ]
            ]);

        } catch (\Exception $e) {
            Log::error('Get nearby drivers failed: ' . $e->getMessage());
            return response()->json([
                'status' => false,
                'message' => 'Failed to get nearby drivers',
                'error' => $e->getMessage()
            ], 500);
        }
    }
}
