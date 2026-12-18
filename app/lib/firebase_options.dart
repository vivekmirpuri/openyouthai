// Placeholder values: put your own Firebase web config here (Firebase console > Project settings > Your apps,
// or `flutterfire configure`). `web` is the production project, `DefaultFirebaseOptionsDev.web` the development one.
// ignore_for_file: lines_longer_than_80_chars, avoid_classes_with_only_static_members
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
      apiKey: "YOUR_PROD_API_KEY",
      authDomain: "YOUR_PROD_PROJECT_ID.firebaseapp.com",
      projectId: "YOUR_PROD_PROJECT_ID",
      storageBucket: "YOUR_PROD_PROJECT_ID.firebasestorage.app",
      messagingSenderId: "YOUR_PROD_SENDER_ID",
      appId: "YOUR_PROD_APP_ID",
      measurementId: "YOUR_PROD_MEASUREMENT_ID"
  );

}

class DefaultFirebaseOptionsDev {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
      apiKey: "YOUR_DEV_API_KEY",
      authDomain: "YOUR_DEV_PROJECT_ID.firebaseapp.com",
      projectId: "YOUR_DEV_PROJECT_ID",
      storageBucket: "YOUR_DEV_PROJECT_ID.firebasestorage.app",
      messagingSenderId: "YOUR_DEV_SENDER_ID",
      appId: "YOUR_DEV_APP_ID",
      measurementId: "YOUR_DEV_MEASUREMENT_ID"
  );
}