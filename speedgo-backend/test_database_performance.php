<?php

// Database Performance Test Script
// This will help identify slow queries causing timeout issues

// Bootstrap Laravel application
require_once 'vendor/autoload.php';

$app = require_once 'bootstrap/app.php';
$app->make('Illuminate\Contracts\Console\Kernel')->bootstrap();

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

echo "🚀 Testing Database Performance...\n\n";

// Test 1: Basic connection
echo "1. Testing database connection...\n";
$start = microtime(true);
try {
    DB::connection()->getPdo();
    $time = (microtime(true) - $start) * 1000;
    echo "   ✅ Connection successful in {$time}ms\n";
} catch (Exception $e) {
    echo "   ❌ Connection failed: " . $e->getMessage() . "\n";
    exit(1);
}

// Test 2: Count rides
echo "\n2. Testing rides count query...\n";
$start = microtime(true);
try {
    $count = DB::table('rides')->count();
    $time = (microtime(true) - $start) * 1000;
    echo "   ✅ Total rides: {$count} in {$time}ms\n";
} catch (Exception $e) {
    echo "   ❌ Count query failed: " . $e->getMessage() . "\n";
}

// Test 3: Get rides for driver (the slow query)
echo "\n3. Testing driver rides query (the problematic one)...\n";
$start = microtime(true);
try {
    $rides = DB::table('rides')
        ->select('id', 'status', 'customer_id', 'pickup_location', 'dropoff_location', 'created_at')
        ->where('driver_id', 1) // Test with driver ID 1
        ->orderBy('created_at', 'desc')
        ->limit(20)
        ->get();
    
    $time = (microtime(true) - $start) * 1000;
    echo "   ✅ Driver rides query: " . count($rides) . " rides in {$time}ms\n";
    
    if ($time > 1000) {
        echo "   ⚠️  WARNING: Query is SLOW (>1 second)\n";
    }
} catch (Exception $e) {
    echo "   ❌ Driver rides query failed: " . $e->getMessage() . "\n";
}

// Test 4: Get rides for customer
echo "\n4. Testing customer rides query...\n";
$start = microtime(true);
try {
    $rides = DB::table('rides')
        ->select('id', 'status', 'fare', 'ai_fare', 'created_at')
        ->where('customer_id', 1) // Test with customer ID 1
        ->orderBy('created_at', 'desc')
        ->limit(20)
        ->get();
    
    $time = (microtime(true) - $start) * 1000;
    echo "   ✅ Customer rides query: " . count($rides) . " rides in {$time}ms\n";
    
    if ($time > 1000) {
        echo "   ⚠️  WARNING: Query is SLOW (>1 second)\n";
    }
} catch (Exception $e) {
    echo "   ❌ Customer rides query failed: " . $e->getMessage() . "\n";
}

// Test 5: Check table structure
echo "\n5. Checking rides table structure...\n";
try {
    $columns = Schema::getColumnListing('rides');
    echo "   ✅ Rides table has " . count($columns) . " columns\n";
    
    // Check for important columns
    $importantColumns = ['id', 'driver_id', 'customer_id', 'status', 'fare', 'ai_fare', 'created_at'];
    foreach ($importantColumns as $col) {
        if (in_array($col, $columns)) {
            echo "   ✅ Column '{$col}' exists\n";
        } else {
            echo "   ❌ Column '{$col}' MISSING\n";
        }
    }
} catch (Exception $e) {
    echo "   ❌ Table structure check failed: " . $e->getMessage() . "\n";
}

// Test 6: Check indexes
echo "\n6. Checking database indexes...\n";
try {
    $indexes = DB::select("SHOW INDEX FROM rides");
    echo "   ✅ Found " . count($indexes) . " indexes\n";
    
    foreach ($indexes as $index) {
        echo "   📍 Index: {$index->Key_name} on {$index->Column_name}\n";
    }
} catch (Exception $e) {
    echo "   ❌ Index check failed: " . $e->getMessage() . "\n";
}

echo "\n🎯 Performance Test Complete!\n";
echo "If queries are slow (>1000ms), run the optimize_rides_table.sql file\n";
echo "This will add indexes to speed up the slow queries.\n";
