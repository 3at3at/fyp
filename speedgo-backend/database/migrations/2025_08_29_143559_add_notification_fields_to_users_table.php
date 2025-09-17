<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            // FCM Token fields
            $table->text('fcm_token')->nullable()->after('longitude');
            $table->string('device_type')->nullable()->after('fcm_token'); // android, ios
            
            // Notification preferences
            $table->boolean('push_notifications')->default(true)->after('device_type');
            $table->boolean('chat_notifications')->default(true)->after('push_notifications');
            $table->boolean('ride_notifications')->default(true)->after('chat_notifications');
            $table->boolean('marketing_notifications')->default(false)->after('ride_notifications');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn([
                'fcm_token',
                'device_type',
                'push_notifications',
                'chat_notifications',
                'ride_notifications',
                'marketing_notifications',
            ]);
        });
    }
};
