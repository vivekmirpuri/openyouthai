import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:universal_html/html.dart' as html;

/// `--dart-define USE_EMULATORS=true`: the app talks to the Firebase emulators
/// on this machine (ports in firebase.json) with the demo project
/// `demo-youthai`, so it runs with no Firebase project and no keys.
const usarEmuladores = bool.fromEnvironment('USE_EMULATORS');
const _host = 'localhost';
const _auth = 'http://$_host:9099';

FirebaseOptions opcionesEmuladores(FirebaseOptions o) => o.copyWith(
      apiKey: 'demo-key',
      projectId: 'demo-youthai',
      authDomain: 'demo-youthai.firebaseapp.com',
      storageBucket: 'demo-youthai.appspot.com',
    );

/// Before Firebase.initializeApp. FlutterFire web restores a saved session
/// inside initializeApp, before the app can point Auth at the emulator, and
/// that restore would go to Google with the demo key. Debug builds read the
/// emulator address from this key first, so the session survives reloads;
/// release builds start signed out instead.
Future<void> prepararEmuladores() async {
  if (!kIsWeb) return;
  if (kDebugMode) {
    html.window.sessionStorage['[DEFAULT]-firebaseEmulatorOrigin'] = _auth;
  } else {
    await html.window.indexedDB?.deleteDatabase('firebaseLocalStorageDb');
  }
}

/// After Firebase.initializeApp.
Future<void> conectarEmuladores() async {
  await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(_host, 8080);
  FirebaseFunctions.instanceFor(region: 'us-central1').useFunctionsEmulator(_host, 5001);
  await FirebaseStorage.instance.useStorageEmulator(_host, 9199);
}

/// URL of an HTTP function in us-central1, in the cloud or in the emulator.
Uri urlFuncion(String nombre) {
  final proyecto = Firebase.app().options.projectId;
  return usarEmuladores
      ? Uri.parse('http://$_host:5001/$proyecto/us-central1/$nombre')
      : Uri.parse('https://us-central1-$proyecto.cloudfunctions.net/$nombre');
}
