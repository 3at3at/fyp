# Motorcycle Information Feature Guide

## Overview
This feature allows customers to see detailed motorcycle information when a driver accepts their ride, including:
- Motorcycle brand and model
- Motorcycle color
- License plate number
- Motorcycle year

## What Was Implemented

### Backend Changes (Laravel)

#### 1. Database Migration
- **File**: `speedgo-backend/database/migrations/2025_08_31_125908_add_motorcycle_info_to_users_table.php`
- **Added Fields**:
  - `motorcycle_brand` - Brand of the motorcycle (e.g., Honda, Yamaha)
  - `motorcycle_model` - Model of the motorcycle (e.g., CBR 150R, YZF R15)
  - `motorcycle_color` - Color of the motorcycle
  - `license_plate` - License plate number
  - `motorcycle_year` - Year of the motorcycle

#### 2. Updated User Model
- **File**: `speedgo-backend/app/Models/User.php`
- **Changes**: Added motorcycle fields to `$fillable` array

#### 3. Updated RideController
- **File**: `speedgo-backend/app/Http/Controllers/Api/RideController.php`
- **Changes**: 
  - Modified `getActiveRides()` to include motorcycle information
  - Added `driver_motorcycle` object in API response

#### 4. Updated CustomerController
- **File**: `speedgo-backend/app/Http/Controllers/Api/CustomerController.php`
- **Changes**: 
  - Modified `getRideHistory()` to include motorcycle information
  - Added motorcycle details to ride history responses

### Frontend Changes (Flutter)

#### 1. Updated ActiveRide Model
- **File**: `speedgo_customer_app/lib/features/tracking/models/active_ride.dart`
- **Changes**:
  - Added `DriverMotorcycle` class to handle motorcycle data
  - Updated `ActiveRide` class to include `driverMotorcycle` field
  - Added JSON serialization/deserialization for motorcycle data

#### 2. Updated Active Rides Screen
- **File**: `speedgo_customer_app/lib/features/tracking/screens/active_rides_screen.dart`
- **Changes**:
  - Added motorcycle information display in driver info section
  - Shows motorcycle brand, model, color, and license plate
  - Added color indicator for motorcycle color
  - Added `_getColorFromString()` method to convert color names to actual colors

#### 3. Updated Home Screen
- **File**: `speedgo_customer_app/lib/features/home/screens/home_screen.dart`
- **Changes**:
  - Modified ride acceptance notification to show motorcycle information
  - Displays motorcycle details in the notification snackbar

## How It Works

### When Driver Accepts a Ride
1. Customer books a ride
2. Driver accepts the ride
3. Backend returns driver information including motorcycle details
4. Customer app displays:
   - Driver name and phone number
   - Motorcycle brand and model
   - Motorcycle color (with visual indicator)
   - License plate number
   - Motorcycle year

### API Response Structure
```json
{
  "ride_id": 123,
  "driver_id": 456,
  "driver_name": "John Driver",
  "driver_phone": "+1234567890",
  "driver_motorcycle": {
    "brand": "Honda",
    "model": "CBR 150R",
    "color": "Red",
    "license_plate": "ABC-123",
    "year": "2022"
  },
  "pickup_location": "123 Main St",
  "dropoff_location": "456 Oak Ave",
  "status": "accepted"
}
```

## Testing the Feature

### Prerequisites
1. Ensure both customer and driver apps are running
2. Make sure drivers have motorcycle information in the database
3. Verify the migration has been run

### Test Scenarios

#### Test 1: Driver Accepts Ride
1. Open customer app and book a ride
2. Open driver app and accept the ride
3. **Expected Result**: Customer sees notification with driver name and motorcycle information
4. **Expected Result**: Customer can view detailed motorcycle info in active rides screen

#### Test 2: View Motorcycle Information
1. After driver accepts ride, go to active rides screen
2. **Expected Result**: See motorcycle brand, model, color, and license plate
3. **Expected Result**: Color indicator shows the actual motorcycle color

#### Test 3: Ride History
1. Complete a ride
2. Check ride history
3. **Expected Result**: Motorcycle information is preserved in ride history

### Manual Testing Steps

#### Backend Testing
```bash
# Check if motorcycle fields exist in database
php artisan tinker
>>> App\Models\User::where('role', 'driver')->first()->motorcycle_brand

# Test API endpoint
curl -X GET http://your-api-url/api/customer/active-rides \
  -H "Authorization: Bearer YOUR_TOKEN"
```

#### Frontend Testing
1. Open customer app
2. Book a ride
3. Accept ride from driver app
4. Check notification shows motorcycle info
5. Go to active rides screen
6. Verify motorcycle details are displayed correctly

## Sample Motorcycle Data
The system has been populated with sample motorcycle data for all 6 drivers:
- **Driver One (ID: 3)**: Honda CBR 150R (Red) - ABC-123
- **Driver Two (ID: 4)**: Yamaha YZF R15 (Blue) - XYZ-789
- **Driver Three (ID: 5)**: Kawasaki Ninja 250 (Green) - DEF-456
- **Test Driver (ID: 7)**: Suzuki GSX-R150 (Black) - GHI-789
- **Driver Two (ID: 8)**: Ducati Monster 797 (Red) - JKL-012
- **Driver Three (ID: 9)**: Honda CBR 150R (Red) - ABC-123

## Future Enhancements
1. Add motorcycle photos
2. Add motorcycle specifications (engine size, fuel type)
3. Add motorcycle maintenance history
4. Add motorcycle insurance information
5. Allow drivers to update their motorcycle information
6. Add motorcycle verification system

## Troubleshooting

### Common Issues
1. **No motorcycle information displayed**: Check if driver has motorcycle data in database
2. **Color not showing correctly**: Verify color name is supported in `_getColorFromString()` method
3. **API errors**: Check if migration has been run successfully

### Debugging
- Check Laravel logs: `storage/logs/laravel.log`
- Verify database fields exist: `DESCRIBE users;`
- Test API endpoints directly with Postman or curl
