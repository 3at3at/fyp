# Test Driver Locations with Postman

## Step 1: Get Driver Token
1. **POST** `http://192.168.10.60:8000/api/auth/login`
2. **Body**:
```json
{
    "email": "driver@example.com",
    "password": "password"
}
```
3. **Copy the token** from response

## Step 2: Test Different Locations

### Location 1: Beirut Downtown
**POST** `http://192.168.10.60:8000/api/gps/update-location`
**Headers**: `Authorization: Bearer YOUR_TOKEN`
**Body**:
```json
{
    "latitude": 33.8935,
    "longitude": 35.5018
}
```

### Location 2: Hamra
**POST** `http://192.168.10.60:8000/api/gps/update-location`
**Headers**: `Authorization: Bearer YOUR_TOKEN`
**Body**:
```json
{
    "latitude": 33.8966,
    "longitude": 35.4823
}
```

### Location 3: Hazmieh
**POST** `http://192.168.10.60:8000/api/gps/update-location`
**Headers**: `Authorization: Bearer YOUR_TOKEN`
**Body**:
```json
{
    "latitude": 33.8553,
    "longitude": 35.5359
}
```

### Location 4: Airport
**POST** `http://192.168.10.60:8000/api/gps/update-location`
**Headers**: `Authorization: Bearer YOUR_TOKEN`
**Body**:
```json
{
    "latitude": 33.8131,
    "longitude": 35.4883
}
```

### Location 5: Jounieh
**POST** `http://192.168.10.60:8000/api/gps/update-location`
**Headers**: `Authorization: Bearer YOUR_TOKEN`
**Body**:
```json
{
    "latitude": 33.9806,
    "longitude": 35.6178
}
```

## Step 3: Check Customer App
After each location update:
1. **Open customer app**
2. **Book a ride** (if not already booked)
3. **Wait for driver to accept**
4. **Watch the blue marker** → Should show the new location
5. **Click "Find Driver"** → Should zoom to the new location

## Expected Results
- **Blue marker** should move to the new coordinates
- **Route line** should stay between pickup and dropoff
- **Driver info** should show the new location
- **"Find Driver"** should zoom to the new location
