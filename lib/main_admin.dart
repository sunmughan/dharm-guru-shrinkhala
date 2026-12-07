import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/admin_screens.dart';
import 'services/astrologer_service.dart';
import 'services/firebase_service.dart';

/// Admin entrypoint. Build or run with:
/// flutter run --flavor admin -t lib/main_admin.dart
/// flutter build apk --release --flavor admin -t lib/main_admin.dart
/// Same Firebase project and same auth system as the user app.
/// The setup message only shows when Firebase itself fails to
/// initialise, see FirebaseService.
/// No default admin account is seeded anywhere: a fresh install
/// opens the setup screen, and the invite code gates the only
/// two admin accounts. See FIREBASE-SETUP.md section 11 for
/// the console steps that make setup work.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool firebaseReady = true;
  String? firebaseError;
  try {
    await FirebaseService.initialise();
    // Phase 10, best effort: create the Hans Ojha record
    // when it does not exist yet. The app is signed out at
    // this point, so the rules may refuse the write; Manage
    // Astrologers creates it once the owner is signed in.
    // A failure here never blocks the app from starting.
    unawaited(() async {
      try {
        await AstrologerService().ensureHansOjhaRecord();
      } catch (_) {
        // Created later from Manage Astrologers instead.
      }
    }());
  } catch (error) {
    firebaseReady = false;
    firebaseError = FirebaseService.lastInitError ?? error.toString();
  }
  runApp(
    DharmGuruAdminApp(
      firebaseReady: firebaseReady,
      firebaseError: firebaseError,
    ),
  );
}
