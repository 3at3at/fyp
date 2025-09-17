<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class OptimizedRideController extends Controller
{
    /**
     * Get rides for driver with optimized queries
     * This fixes the timeout issues
     */
    public function getDriverRides(Request $request)
    {
        try {
            $driverId = $request->user()->id;
            
            // Start timing for performance monitoring
            $startTime = microtime(true);
            
            // Optimized query with specific field selection and limits
            $rides = DB::table('rides')
                ->select([
                    'id',
                    'customer_id',
                    'status',
                    'pickup_location',
                    'dropoff_location',
                    'pickup_latitude',
                    'pickup_longitude',
                    'destination_latitude',
                    'destination_longitude',
                    'fare',
                    'ai_fare',
                    'created_at',
                    'updated_at'
                ])
                ->where('driver_id', $driverId)
                ->orderBy('created_at', 'desc')
                ->limit(50) // Limit to prevent large result sets
                ->get();
            
            // Calculate query time
            $queryTime = (microtime(true) - $startTime) * 1000;
            
            // Log performance metrics
            Log::info("Driver rides query completed in {$queryTime}ms", [
                'driver_id' => $driverId,
                'rides_count' => count($rides),
                'query_time_ms' => $queryTime
            ]);
            
            // If query is slow, log warning
            if ($queryTime > 1000) {
                Log::warning("SLOW QUERY: Driver rides took {$queryTime}ms", [
                    'driver_id' => $driverId,
                    'query_time_ms' => $queryTime
                ]);
            }
            
            return response()->json([
                'status' => true,
                'rides' => $rides,
                'performance' => [
                    'query_time_ms' => round($queryTime, 2),
                    'rides_count' => count($rides)
                ]
            ]);
            
        } catch (\Exception $e) {
            Log::error('Error fetching driver rides', [
                'driver_id' => $request->user()->id ?? 'unknown',
                'error' => $e->getMessage(),
                'trace' => $e->getTraceAsString()
            ]);
            
            return response()->json([
                'status' => false,
                'message' => 'Failed to fetch rides',
                'error' => $e->getMessage()
            ], 500);
        }
    }
    
    /**
     * Get rides for customer with optimized queries
     */
    public function getCustomerRides(Request $request)
    {
        try {
            $customerId = $request->user()->id;
            
            // Start timing for performance monitoring
            $startTime = microtime(true);
            
            // Optimized query for customer rides
            $rides = DB::table('rides')
                ->select([
                    'id',
                    'driver_id',
                    'status',
                    'pickup_location',
                    'dropoff_location',
                    'fare',
                    'ai_fare',
                    'base_fare',
                    'final_fare',
                    'fare_factors',
                    'fare_confidence',
                    'fare_calculated_at',
                    'completed_at',
                    'created_at',
                    'updated_at'
                ])
                ->where('customer_id', $customerId)
                ->orderBy('created_at', 'desc')
                ->limit(100) // Limit to prevent large result sets
                ->get();
            
            // Calculate query time
            $queryTime = (microtime(true) - $startTime) * 1000;
            
            // Log performance metrics
            Log::info("Customer rides query completed in {$queryTime}ms", [
                'customer_id' => $customerId,
                'rides_count' => count($rides),
                'query_time_ms' => $queryTime
            ]);
            
            return response()->json([
                'status' => true,
                'rides' => $rides,
                'performance' => [
                    'query_time_ms' => round($queryTime, 2),
                    'rides_count' => count($rides)
                ]
            ]);
            
        } catch (\Exception $e) {
            Log::error('Error fetching customer rides', [
                'customer_id' => $request->user()->id ?? 'unknown',
                'error' => $e->getMessage()
            ]);
            
            return response()->json([
                'status' => false,
                'message' => 'Failed to fetch rides',
                'error' => $e->getMessage()
            ], 500);
        }
    }
    
    /**
     * Get ride statistics for profile (optimized)
     */
    public function getRideStats(Request $request)
    {
        try {
            $userId = $request->user()->id;
            $userType = $request->user()->role ?? 'customer';
            
            $startTime = microtime(true);
            
            if ($userType === 'driver') {
                // Driver stats
                $stats = DB::table('rides')
                    ->selectRaw('
                        COUNT(*) as total_rides,
                        COUNT(CASE WHEN status = "completed" THEN 1 END) as completed_rides,
                        SUM(CASE WHEN status = "completed" THEN COALESCE(fare, ai_fare, 0) ELSE 0 END) as total_earned
                    ')
                    ->where('driver_id', $userId)
                    ->first();
            } else {
                // Customer stats
                $stats = DB::table('rides')
                    ->selectRaw('
                        COUNT(*) as total_rides,
                        COUNT(CASE WHEN status = "completed" THEN 1 END) as completed_rides,
                        SUM(CASE WHEN status = "completed" THEN COALESCE(fare, ai_fare, 0) ELSE 0 END) as total_spent
                    ')
                    ->where('customer_id', $userId)
                    ->first();
            }
            
            $queryTime = (microtime(true) - $startTime) * 1000;
            
            Log::info("Ride stats query completed in {$queryTime}ms", [
                'user_id' => $userId,
                'user_type' => $userType,
                'query_time_ms' => $queryTime
            ]);
            
            return response()->json([
                'status' => true,
                'stats' => $stats,
                'performance' => [
                    'query_time_ms' => round($queryTime, 2)
                ]
            ]);
            
        } catch (\Exception $e) {
            Log::error('Error fetching ride stats', [
                'user_id' => $request->user()->id ?? 'unknown',
                'error' => $e->getMessage()
            ]);
            
            return response()->json([
                'status' => false,
                'message' => 'Failed to fetch ride stats',
                'error' => $e->getMessage()
            ], 500);
        }
    }
}
