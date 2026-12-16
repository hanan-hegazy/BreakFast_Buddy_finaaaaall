import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:breakfast_buddy/firebase_options.dart';

/// Points the app at the local Firebase emulator suite instead of the real
/// project.
///
/// Off by default. A build with `--dart-define=FIREBASE_EMULATOR=true` uses a
/// demo project id, so a local run can never read or write production data.
/// See docs/recommendation-data.md for the commands.
class FirebaseEmulator {
  const FirebaseEmulator._();

  static const bool enabled = bool.fromEnvironment('FIREBASE_EMULATOR');

  static const String host = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: 'localhost',
  );

  static const int authPort = int.fromEnvironment(
    'FIREBASE_AUTH_EMULATOR_PORT',
    defaultValue: 9099,
  );

  static const int firestorePort = int.fromEnvironment(
    'FIREBASE_FIRESTORE_EMULATOR_PORT',
    defaultValue: 8080,
  );

  /// A throwaway project, not the one in firebase_options.dart.
  static const FirebaseOptions demoOptions = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:web:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'demo-breakfast-buddy',
    authDomain: 'demo-breakfast-buddy.firebaseapp.com',
    storageBucket: 'demo-breakfast-buddy.appspot.com',
  );

  static FirebaseOptions get options =>
      enabled ? demoOptions : DefaultFirebaseOptions.currentPlatform;

  /// Sends auth and Firestore traffic to the emulators. A no-op in a normal
  /// build, so nothing changes for the shop.
  static void connect() {
    if (!enabled) return;

    FirebaseAuth.instance.useAuthEmulator(host, authPort);
    FirebaseFirestore.instance.useFirestoreEmulator(host, firestorePort);
  }
}
