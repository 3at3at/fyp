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
            // Motorcycle information for drivers
            $table->string('motorcycle_brand')->nullable()->after('marketing_notifications');
            $table->string('motorcycle_model')->nullable()->after('motorcycle_brand');
            $table->string('motorcycle_color')->nullable()->after('motorcycle_model');
            $table->string('license_plate')->nullable()->after('motorcycle_color');
            $table->string('motorcycle_year')->nullable()->after('license_plate');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn([
                'motorcycle_brand',
                'motorcycle_model', 
                'motorcycle_color',
                'license_plate',
                'motorcycle_year'
            ]);
        });
    }
};
