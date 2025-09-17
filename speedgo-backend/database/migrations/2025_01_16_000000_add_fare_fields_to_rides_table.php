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
        Schema::table('rides', function (Blueprint $table) {
            // Add fare-related fields
            $table->decimal('ai_fare', 8, 2)->nullable()->comment('AI-calculated fare at booking time');
            $table->decimal('base_fare', 8, 2)->nullable()->comment('Base fare before AI adjustments');
            $table->decimal('final_fare', 8, 2)->nullable()->comment('Final fare paid by customer');
            $table->json('fare_factors')->nullable()->comment('AI fare calculation factors');
            $table->decimal('fare_confidence', 3, 2)->nullable()->comment('AI fare confidence level (0.00-1.00)');
            $table->timestamp('fare_calculated_at')->nullable()->comment('When the fare was calculated');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('rides', function (Blueprint $table) {
            $table->dropColumn([
                'ai_fare',
                'base_fare', 
                'final_fare',
                'fare_factors',
                'fare_confidence',
                'fare_calculated_at'
            ]);
        });
    }
};
