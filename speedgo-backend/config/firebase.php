<?php

return [
    // HTTP v1 credentials path.
    // You can set FIREBASE_CREDENTIALS to an absolute path or relative path.
    // Default points to storage/app/firebase-service-account.json
    'credentials' => env('FIREBASE_CREDENTIALS', storage_path('app/firebase-service-account.json')),

    // Optional: project id override (normally included in the service account json)
    'project' => env('FIREBASE_PROJECT', null),
];


