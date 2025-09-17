<?php

namespace App\Providers;

use Illuminate\Support\ServiceProvider;
use Kreait\Firebase\Factory;
use Kreait\Firebase\Contract\Messaging as FirebaseMessaging;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        // Bind Firebase Messaging using service account for HTTP v1
        $this->app->singleton(FirebaseMessaging::class, function ($app) {
            $credentials = config('firebase.credentials', storage_path('app/firebase-service-account.json'));
            $factory = (new Factory())->withServiceAccount($credentials);
            return $factory->createMessaging();
        });
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        //
    }
}
