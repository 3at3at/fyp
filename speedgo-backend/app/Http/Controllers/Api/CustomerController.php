<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Validator;
use App\Models\Customer;
use App\Models\Ride;
use App\Models\emergency_contacts;

class CustomerController extends Controller
{
    /**
     * Get customer profile
     */
    public function getProfile(Request $request)
    {
        $customer = Auth::user();
        
        return response()->json([
            'id' => $customer->id,
            'name' => $customer->name,
            'email' => $customer->email,
            'phone' => $customer->phone,
            'created_at' => $customer->created_at,
        ]);
    }

    /**
     * Update customer profile
     */
    public function updateProfile(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'required|string|max:255',
            'email' => 'nullable|email|max:255|unique:users,email,' . Auth::id(),
        ]);

        if ($validator->fails()) {
            return response()->json([
                'message' => 'Validation failed',
                'errors' => $validator->errors()
            ], 422);
        }

        $customer = Auth::user();
        $customer->name = $request->name;
        
        if ($request->has('email')) {
            $customer->email = $request->email;
        }
        
        $customer->save();

        return response()->json([
            'message' => 'Profile updated successfully',
            'customer' => [
                'id' => $customer->id,
                'name' => $customer->name,
                'email' => $customer->email,
                'phone' => $customer->phone,
            ]
        ]);
    }

    /**
     * Get customer ride history
     */
    public function getRideHistory(Request $request)
    {
        $customer = Auth::user();
        
        $rides = Ride::where('customer_id', $customer->id)
            ->with(['driver:id,name,phone,motorcycle_brand,motorcycle_model,motorcycle_color,license_plate,motorcycle_year'])
            ->orderBy('created_at', 'desc')
            ->get()
            ->map(function ($ride) {
                return [
                    'id' => $ride->id,
                    'pickup_location' => $ride->pickup_location,
                    'dropoff_location' => $ride->dropoff_location,
                    'status' => $ride->status,
                    'fare' => $ride->fare ?? 0.0,
                    'ai_fare' => $ride->ai_fare,
                    'base_fare' => $ride->base_fare,
                    'final_fare' => $ride->final_fare,
                    'fare_factors' => $ride->fare_factors,
                    'fare_confidence' => $ride->fare_confidence,
                    'fare_calculated_at' => $ride->fare_calculated_at,
                    'completed_at' => $ride->completed_at,
                    'created_at' => $ride->created_at,
                    'scheduled_at' => $ride->scheduled_at,
                    'driver' => $ride->driver && $ride->driver->id ? [
                        'id' => $ride->driver->id,
                        'name' => $ride->driver->name ?? 'Unknown Driver',
                        'phone' => $ride->driver->phone ?? 'N/A',
                        'motorcycle' => [
                            'brand' => $ride->driver->motorcycle_brand,
                            'model' => $ride->driver->motorcycle_model,
                            'color' => $ride->driver->motorcycle_color,
                            'license_plate' => $ride->driver->license_plate,
                            'year' => $ride->driver->motorcycle_year,
                        ],
                    ] : null,
                ];
            });

        return response()->json([
            'rides' => $rides
        ]);
    }

    /**
     * Get customer ride statistics
     */
    public function getRideStats(Request $request)
    {
        $customer = Auth::user();
        
        $totalRides = Ride::where('customer_id', $customer->id)->count();
        $totalSpent = Ride::where('customer_id', $customer->id)
            ->where('status', 'completed')
            ->sum('fare');
        $completedRides = Ride::where('customer_id', $customer->id)
            ->where('status', 'completed')
            ->count();

        return response()->json([
            'total_rides' => $totalRides,
            'total_spent' => $totalSpent,
            'completed_rides' => $completedRides,
        ]);
    }

    /**
     * Get emergency contacts
     */
    public function getEmergencyContacts(Request $request)
    {
        $customer = Auth::user();
        
        \Log::info('Getting emergency contacts for user: ' . $customer->id);
        
        $contacts = emergency_contacts::where('user_id', $customer->id)
            ->orderBy('created_at', 'desc')
            ->get()
            ->map(function ($contact) {
                return [
                    'id' => $contact->id,
                    'name' => $contact->name,
                    'phone' => $contact->phone,
                    'relationship' => $contact->relationship ?? 'Contact',
                    'created_at' => $contact->created_at,
                ];
            });

        \Log::info('Found ' . $contacts->count() . ' contacts');

        return response()->json([
            'contacts' => $contacts
        ]);
    }

    /**
     * Add emergency contact
     */
    public function addEmergencyContact(Request $request)
    {
        \Log::info('Adding emergency contact', $request->all());
        
        $validator = Validator::make($request->all(), [
            'name' => 'required|string|max:255',
            'phone' => 'required|string|max:20',
            'relationship' => 'nullable|string|max:100',
        ]);

        if ($validator->fails()) {
            \Log::error('Validation failed', $validator->errors()->toArray());
            return response()->json([
                'message' => 'Validation failed',
                'errors' => $validator->errors()
            ], 422);
        }

        $customer = Auth::user();
        \Log::info('Creating contact for user: ' . $customer->id);
        
        try {
            $contact = emergency_contacts::create([
                'user_id' => $customer->id,
                'name' => $request->name,
                'phone' => $request->phone,
                'relationship' => $request->relationship ?? 'Contact',
            ]);
            
            \Log::info('Contact created successfully', ['contact_id' => $contact->id]);

            return response()->json([
                'message' => 'Emergency contact added successfully',
                'contact' => [
                    'id' => $contact->id,
                    'name' => $contact->name,
                    'phone' => $contact->phone,
                    'relationship' => $contact->relationship,
                ]
            ], 201);
        } catch (\Exception $e) {
            \Log::error('Error creating contact: ' . $e->getMessage());
            return response()->json([
                'message' => 'Error creating contact: ' . $e->getMessage()
            ], 500);
        }
    }

    /**
     * Update emergency contact
     */
    public function updateEmergencyContact(Request $request, $id)
    {
        \Log::info('=== UPDATE EMERGENCY CONTACT CALLED ===');
        \Log::info('Updating emergency contact', [
            'id' => $id, 
            'id_type' => gettype($id),
            'data' => $request->all(),
            'method' => $request->method(),
            'url' => $request->url(),
            'headers' => $request->headers->all()
        ]);
        
        $validator = Validator::make($request->all(), [
            'name' => 'required|string|max:255',
            'phone' => 'required|string|max:20',
            'relationship' => 'nullable|string|max:100',
        ]);

        if ($validator->fails()) {
            \Log::error('Validation failed for update', $validator->errors()->toArray());
            return response()->json([
                'message' => 'Validation failed',
                'errors' => $validator->errors()
            ], 422);
        }

        $customer = Auth::user();
        \Log::info('Updating contact for user: ' . $customer->id);
        
        $contact = emergency_contacts::where('id', $id)
            ->where('user_id', $customer->id)
            ->first();

        if (!$contact) {
            \Log::error('Contact not found for update', ['id' => $id, 'user_id' => $customer->id]);
            return response()->json([
                'message' => 'Emergency contact not found'
            ], 404);
        }

        try {
            $contact->update([
                'name' => $request->name,
                'phone' => $request->phone,
                'relationship' => $request->relationship ?? 'Contact',
            ]);
            
            \Log::info('Contact updated successfully', ['contact_id' => $contact->id]);

            return response()->json([
                'message' => 'Emergency contact updated successfully',
                'contact' => [
                    'id' => $contact->id,
                    'name' => $contact->name,
                    'phone' => $contact->phone,
                    'relationship' => $contact->relationship,
                ]
            ]);
        } catch (\Exception $e) {
            \Log::error('Error updating contact: ' . $e->getMessage());
            return response()->json([
                'message' => 'Error updating contact: ' . $e->getMessage()
            ], 500);
        }
    }

    /**
     * Delete emergency contact
     */
    public function deleteEmergencyContact(Request $request, $id)
    {
        \Log::info('=== DELETE EMERGENCY CONTACT CALLED ===');
        \Log::info('Deleting emergency contact', [
            'id' => $id,
            'id_type' => gettype($id),
            'method' => $request->method(),
            'url' => $request->url(),
            'headers' => $request->headers->all()
        ]);
        
        $customer = Auth::user();
        \Log::info('Deleting contact for user: ' . $customer->id);
        
        $contact = emergency_contacts::where('id', $id)
            ->where('user_id', $customer->id)
            ->first();

        if (!$contact) {
            \Log::error('Contact not found for deletion', ['id' => $id, 'user_id' => $customer->id]);
            return response()->json([
                'message' => 'Emergency contact not found'
            ], 404);
        }

        try {
            $contact->delete();
            \Log::info('Contact deleted successfully', ['contact_id' => $id]);

            return response()->json([
                'message' => 'Emergency contact deleted successfully'
            ]);
        } catch (\Exception $e) {
            \Log::error('Error deleting contact: ' . $e->getMessage());
            return response()->json([
                'message' => 'Error deleting contact: ' . $e->getMessage()
            ], 500);
        }
    }
}
