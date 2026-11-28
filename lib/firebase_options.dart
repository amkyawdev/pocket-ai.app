// GENERATED from google-services.json (project: pocket-ai-bce8d)
//
// This is the standard FlutterFire default-options file for the Android
// Firebase app. For a fully managed config (including iOS/web), run:
//   flutterfire configure --project=pocket-ai-bce8d
// once the Firebase CLI is authenticated. Android client config (API key,
// app id) is public client config — not a private key.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions are not configured for web in this build.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for iOS yet. Run '
          'flutterfire configure --project=pocket-ai-bce8d to generate them.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA-NPSgy9Eq_kL5_YINzvU6LOVUEleBtNs',
    appId: '1:852036787291:android:d8147e7a63fb3bf3ca337e',
    messagingSenderId: '852036787291',
    projectId: 'pocket-ai-bce8d',
    storageBucket: 'pocket-ai-bce8d.firebasestorage.app',
  );
}
