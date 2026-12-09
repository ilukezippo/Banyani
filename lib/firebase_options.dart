// Firebase project "banyani" (see docs/firebase-setup-ar.md).
// These identifiers are public by design; access is enforced by
// firestore.rules, not by keeping these secret.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static const bool configured = true;

  static FirebaseOptions get currentPlatform => kIsWeb ? web : android;

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDjThwimLZcIZmpJOKecCubUGvQUuue5DU',
    appId: '1:233109260067:web:1fa2724f9ef3313486ee96',
    messagingSenderId: '233109260067',
    projectId: 'banyani',
    authDomain: 'banyani.firebaseapp.com',
    storageBucket: 'banyani.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDjThwimLZcIZmpJOKecCubUGvQUuue5DU',
    appId: '1:233109260067:android:ee266fe593428de486ee96',
    messagingSenderId: '233109260067',
    projectId: 'banyani',
    storageBucket: 'banyani.firebasestorage.app',
  );
}
