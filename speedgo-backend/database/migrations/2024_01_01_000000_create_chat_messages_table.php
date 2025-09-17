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
        Schema::create('chat_messages', function (Blueprint $table) {
            $table->id();
            $table->string('ride_id');
            $table->string('sender_id');
            $table->string('sender_name');
            $table->enum('sender_type', ['driver', 'customer']);
            $table->text('message');
            $table->boolean('is_read')->default(false);
            $table->timestamps();

            // Indexes for better performance
            $table->index('ride_id');
            $table->index('sender_id');
            $table->index('created_at');
            $table->index(['ride_id', 'is_read']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('chat_messages');
    }
};
