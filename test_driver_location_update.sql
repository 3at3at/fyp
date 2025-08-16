-- Test Driver Location Updates
-- Run these commands in your database to test different driver locations

-- First, check current driver locations
SELECT 
    dl.driver_id,
    u.name as driver_name,
    dl.latitude,
    dl.longitude,
    dl.last_updated
FROM driver_locations dl
JOIN users u ON dl.driver_id = u.id
WHERE u.role = 'driver';

-- Test Location 1: Beirut Downtown
UPDATE driver_locations 
SET 
    latitude = 33.8935, 
    longitude = 35.5018,
    last_updated = NOW()
WHERE driver_id = (SELECT id FROM users WHERE role = 'driver' LIMIT 1);

-- Test Location 2: Hamra
UPDATE driver_locations 
SET 
    latitude = 33.8966, 
    longitude = 35.4823,
    last_updated = NOW()
WHERE driver_id = (SELECT id FROM users WHERE role = 'driver' LIMIT 1);

-- Test Location 3: Hazmieh
UPDATE driver_locations 
SET 
    latitude = 33.8553, 
    longitude = 35.5359,
    last_updated = NOW()
WHERE driver_id = (SELECT id FROM users WHERE role = 'driver' LIMIT 1);

-- Test Location 4: Airport
UPDATE driver_locations 
SET 
    latitude = 33.8131, 
    longitude = 35.4883,
    last_updated = NOW()
WHERE driver_id = (SELECT id FROM users WHERE role = 'driver' LIMIT 1);

-- Test Location 5: Jounieh
UPDATE driver_locations 
SET 
    latitude = 33.9806, 
    longitude = 35.6178,
    last_updated = NOW()
WHERE driver_id = (SELECT id FROM users WHERE role = 'driver' LIMIT 1);

-- Check the updated location
SELECT 
    dl.driver_id,
    u.name as driver_name,
    dl.latitude,
    dl.longitude,
    dl.last_updated
FROM driver_locations dl
JOIN users u ON dl.driver_id = u.id
WHERE u.role = 'driver';
