<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('feedback', function (Blueprint $table) {
            if (!Schema::hasColumn('feedback', 'user_id')) {
                $table->unsignedBigInteger('user_id')->after('id');
            }
            if (!Schema::hasColumn('feedback', 'ride_id')) {
                $table->unsignedBigInteger('ride_id')->after('user_id');
            }
            if (!Schema::hasColumn('feedback', 'rating')) {
                $table->unsignedTinyInteger('rating')->after('ride_id');
            }
            if (!Schema::hasColumn('feedback', 'comment')) {
                $table->string('comment', 500)->nullable()->after('rating');
            }

            // Add FKs if missing (MySQL will error if already exists; ignore in dev if needed)
            // Wrap in try/catch at runtime is not available here, so we rely on fresh DB/apply once.
        });

        // Add foreign keys separately to avoid errors when columns already have data
        try {
            Schema::table('feedback', function (Blueprint $table) {
                $table->foreign('user_id')->references('id')->on('users')->onDelete('cascade');
            });
        } catch (\Throwable $e) {}

        try {
            Schema::table('feedback', function (Blueprint $table) {
                $table->foreign('ride_id')->references('id')->on('rides')->onDelete('cascade');
            });
        } catch (\Throwable $e) {}
    }

    public function down(): void
    {
        Schema::table('feedback', function (Blueprint $table) {
            if (Schema::hasColumn('feedback', 'ride_id')) {
                try { $table->dropForeign(['ride_id']); } catch (\Throwable $e) {}
            }
            if (Schema::hasColumn('feedback', 'user_id')) {
                try { $table->dropForeign(['user_id']); } catch (\Throwable $e) {}
            }
            if (Schema::hasColumn('feedback', 'comment')) {
                $table->dropColumn('comment');
            }
            if (Schema::hasColumn('feedback', 'rating')) {
                $table->dropColumn('rating');
            }
            if (Schema::hasColumn('feedback', 'ride_id')) {
                $table->dropColumn('ride_id');
            }
            if (Schema::hasColumn('feedback', 'user_id')) {
                $table->dropColumn('user_id');
            }
        });
    }
};


