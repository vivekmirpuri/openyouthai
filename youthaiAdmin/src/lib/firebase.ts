'use client';

import { initializeApp, getApps, getApp } from 'firebase/app';
import { getAuth, connectAuthEmulator } from 'firebase/auth';
import { getFirestore, connectFirestoreEmulator } from 'firebase/firestore';
import { getStorage, connectStorageEmulator } from 'firebase/storage';

// Values come from youthaiAdmin/.env.local (see .env.example). Firebase web config
// is not secret, but it is specific to your own Firebase project.
// NEXT_PUBLIC_USE_EMULATORS=true: talk to the local emulators (firebase emulators:start)
// with the demo project, so no Firebase project or real config is needed.
const usarEmuladores = process.env.NEXT_PUBLIC_USE_EMULATORS === 'true';

const firebaseConfig = usarEmuladores ? {
  apiKey: 'demo-key',
  authDomain: 'demo-youthai.firebaseapp.com',
  projectId: 'demo-youthai',
  storageBucket: 'demo-youthai.appspot.com',
} : {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  storageBucket: process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET,
  messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
  measurementId: process.env.NEXT_PUBLIC_FIREBASE_MEASUREMENT_ID,
};

const app = !getApps().length ? initializeApp(firebaseConfig) : getApp();
const auth = getAuth(app);
const db = getFirestore(app);
const storage = getStorage(app);

// The guard keeps hot reload from connecting twice, which the SDK rejects.
if (usarEmuladores && !(auth as { emulatorConfig?: unknown }).emulatorConfig) {
  connectAuthEmulator(auth, 'http://localhost:9099', { disableWarnings: true });
  connectFirestoreEmulator(db, 'localhost', 8080);
  connectStorageEmulator(storage, 'localhost', 9199);
}

export { app, auth, db, storage };
