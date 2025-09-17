-- Optimize rides table for better performance
-- This will fix the timeout issues in the mobile apps

-- Add indexes to speed up ride queries
CREATE INDEX IF NOT EXISTS idx_rides_driver_id ON rides(driver_id);
CREATE INDEX IF NOT EXISTS idx_rides_customer_id ON rides(customer_id);
CREATE INDEX IF NOT EXISTS idx_rides_status ON rides(status);
CREATE INDEX IF NOT EXISTS idx_rides_created_at ON rides(created_at);
CREATE INDEX IF NOT EXISTS idx_rides_updated_at ON rides(updated_at);

-- Add composite indexes for common query patterns
CREATE INDEX IF NOT EXISTS idx_rides_driver_status ON rides(driver_id, status);
CREATE INDEX IF NOT EXISTS idx_rides_customer_status ON rides(customer_id, status);
CREATE INDEX IF NOT EXISTS idx_rides_status_created ON rides(status, created_at);

-- Add indexes for location-based queries
CREATE INDEX IF NOT EXISTS idx_rides_pickup_lat ON rides(pickup_latitude);
CREATE INDEX IF NOT EXISTS idx_rides_pickup_lng ON rides(pickup_longitude);
CREATE INDEX IF NOT EXISTS idx_rides_dest_lat ON rides(destination_latitude);
CREATE INDEX IF NOT EXISTS idx_rides_dest_lng ON rides(destination_longitude);

-- Add index for fare queries
CREATE INDEX IF NOT EXISTS idx_rides_fare ON rides(fare);
CREATE INDEX IF NOT EXISTS idx_rides_ai_fare ON rides(ai_fare);

-- Show current indexes
SHOW INDEX FROM rides;

-- Analyze table for better query planning
ANALYZE TABLE rides;
