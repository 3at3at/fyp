<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('rides', function (Blueprint $table) {
            // Add indexes for better query performance (only if they don't exist)
            if (!$this->indexExists('rides', 'rides_driver_id_index')) {
                $table->index('driver_id'); // For driver rides queries
            }
            if (!$this->indexExists('rides', 'rides_status_index')) {
                $table->index('status'); // For status filtering
            }
            if (!$this->indexExists('rides', 'rides_customer_id_index')) {
                $table->index('customer_id'); // For customer rides queries
            }
            if (!$this->indexExists('rides', 'rides_created_at_index')) {
                $table->index('created_at'); // For ordering
            }
            if (!$this->indexExists('rides', 'rides_driver_id_status_index')) {
                $table->index(['driver_id', 'status']); // Composite index for driver rides with status
            }
            if (!$this->indexExists('rides', 'rides_customer_id_status_index')) {
                $table->index(['customer_id', 'status']); // Composite index for customer rides with status
            }
        });
    }
    
    /**
     * Check if an index exists on a table
     */
    private function indexExists($table, $indexName)
    {
        $indexes = DB::select("SHOW INDEX FROM {$table} WHERE Key_name = ?", [$indexName]);
        return count($indexes) > 0;
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('rides', function (Blueprint $table) {
            $table->dropIndex(['driver_id']);
            $table->dropIndex(['status']);
            $table->dropIndex(['customer_id']);
            $table->dropIndex(['created_at']);
            $table->dropIndex(['driver_id', 'status']);
            $table->dropIndex(['customer_id', 'status']);
        });
    }
};
