import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

Settings firestoreSettings() => const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);

/// Returns false when the Firebase project is not configured yet.
Future<bool> initFirebase() async {
  if (!DefaultFirebaseOptions.configured) return false;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = firestoreSettings();
  return true;
}
