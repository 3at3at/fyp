<?php

// Simple Database Performance Test
// Tests MySQL directly without Laravel

echo "🚀 Simple Database Performance Test...\n\n";

// Database configuration - update these valueswh
$host = 'localhost';
$dbname = 'speedgo_database'; // Your actual database name from phpMyAdmin
$username = 'root';
$password = ''; // No password (leave blank)

echo "1. Testing MySQL connection...\n";
try {
    $pdo = new PDO("mysql:host=$host;dbname=$dbname", $username, $password);
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    echo "   ✅ MySQL connection successful\n";
} catch (PDOException $e) {
    echo "   ❌ MySQL connection failed: " . $e->getMessage() . "\n";
    echo "   💡 Make sure to update database name, username, and password in this file\n";
    exit(1);
}

// Test 2: Count rides
echo "\n2. Testing rides count query...\n";
$start = microtime(true);
try {
    $stmt = $pdo->query("SELECT COUNT(*) as count FROM rides");
    $result = $stmt->fetch(PDO::FETCH_ASSOC);
    $count = $result['count'];
    $time = (microtime(true) - $start) * 1000;
    echo "   ✅ Total rides: {$count} in {$time}ms\n";
    
    if ($time > 1000) {
        echo "   ⚠️  WARNING: Count query is SLOW (>1 second)\n";
    }
} catch (Exception $e) {
    echo "   ❌ Count query failed: " . $e->getMessage() . "\n";
}

// Test 3: Get rides for driver (the problematic query)
echo "\n3. Testing driver rides query (the slow one)...\n";
$start = microtime(true);
try {
    $stmt = $pdo->prepare("
        SELECT id, status, customer_id, pickup_location, dropoff_location, created_at 
        FROM rides 
        WHERE driver_id = ? 
        ORDER BY created_at DESC 
        LIMIT 20
    ");
    $stmt->execute([1]); // Test with driver ID 1
    $rides = $stmt->fetchAll(PDO::FETCH_ASSOC);
    
    $time = (microtime(true) - $start) * 1000;
    echo "   ✅ Driver rides query: " . count($rides) . " rides in {$time}ms\n";
    
    if ($time > 1000) {
        echo "   ⚠️  WARNING: Driver rides query is SLOW (>1 second)\n";
        echo "   🔧 This is causing the timeout issues in your mobile apps!\n";
    }
} catch (Exception $e) {
    echo "   ❌ Driver rides query failed: " . $e->getMessage() . "\n";
}

// Test 4: Get rides for customer
echo "\n4. Testing customer rides query...\n";
$start = microtime(true);
try {
    $stmt = $pdo->prepare("
        SELECT id, status, fare, ai_fare, created_at 
        FROM rides 
        WHERE customer_id = ? 
        ORDER BY created_at DESC 
        LIMIT 20
    ");
    $stmt->execute([1]); // Test with customer ID 1
    $rides = $stmt->fetchAll(PDO::FETCH_ASSOC);
    
    $time = (microtime(true) - $start) * 1000;
    echo "   ✅ Customer rides query: " . count($rides) . " rides in {$time}ms\n";
    
    if ($time > 1000) {
        echo "   ⚠️  WARNING: Customer rides query is SLOW (>1 second)\n";
    }
} catch (Exception $e) {
    echo "   ❌ Customer rides query failed: " . $e->getMessage() . "\n";
}

// Test 5: Check table structure
echo "\n5. Checking rides table structure...\n";
try {
    $stmt = $pdo->query("DESCRIBE rides");
    $columns = $stmt->fetchAll(PDO::FETCH_ASSOC);
    echo "   ✅ Rides table has " . count($columns) . " columns\n";
    
    // Check for important columns
    $importantColumns = ['id', 'driver_id', 'customer_id', 'status', 'fare', 'ai_fare', 'created_at'];
    $existingColumns = array_column($columns, 'Field');
    
    foreach ($importantColumns as $col) {
        if (in_array($col, $existingColumns)) {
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
    $stmt = $pdo->query("SHOW INDEX FROM rides");
    $indexes = $stmt->fetchAll(PDO::FETCH_ASSOC);
    echo "   ✅ Found " . count($indexes) . " indexes\n";
    
    foreach ($indexes as $index) {
        echo "   📍 Index: {$index['Key_name']} on {$index['Column_name']}\n";
    }
    
    if (count($indexes) < 5) {
        echo "   ⚠️  WARNING: Few indexes found. This is likely causing slow queries!\n";
        echo "   🔧 Run the optimize_rides_table.sql file to add indexes.\n";
    }
} catch (Exception $e) {
    echo "   ❌ Index check failed: " . $e->getMessage() . "\n";
}

echo "\n🎯 Performance Test Complete!\n\n";

// Summary and recommendations
if (isset($time) && $time > 1000) {
    echo "🚨 PERFORMANCE ISSUES DETECTED:\n";
    echo "   • Queries are taking >1 second (SLOW)\n";
    echo "   • This is causing timeout errors in mobile apps\n";
    echo "   • Solution: Add database indexes\n\n";
    
    echo "🔧 NEXT STEPS:\n";
    echo "   1. Update database name in this file if needed\n";
    echo "   2. Run: mysql -u root -p < optimize_rides_table.sql\n";
    echo "   3. Run this test again to verify improvement\n";
} else {
    echo "✅ All queries are performing well!\n";
    echo "   • No timeout issues expected\n";
    echo "   • Mobile apps should work smoothly\n";
}

echo "\n💡 TIP: Update the database name, username, and password in this file if needed.\n";
