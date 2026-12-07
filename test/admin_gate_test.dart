import 'dart:async';

import 'package:dharm_guru_shrinkhala/screens/admin_screens.dart';
import 'package:dharm_guru_shrinkhala/services/auth_service.dart';
import 'package:dharm_guru_shrinkhala/services/firestore_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart' as mui;

/// A signed in Google account. The gate only reads the two
/// admin slots for this uid: nothing here creates an admin
/// record, registration happens only on the setup screen.
class _GoogleAuth extends AuthService {
  @override
  Stream<bool> get signedIn => Stream<bool>.value(true);

  @override
  String? get currentUserId => 'google-uid';

  @override
  String? get currentUserEmail => 'owner@gmail.com';

  @override
  bool get currentUserIsAnonymous => false;

  @override
  bool get currentUserHasGoogleProvider => true;

  @override
  bool get currentUserHasPasswordProvider => false;
}

/// Firestore that fails the access read.
class _ReadFailsFirestore extends FirestoreService {
  @override
  Future<bool> isAdmin(String uid) async {
    throw StateError('UNAVAILABLE');
  }
}

/// Firestore that never answers, like a stalled read on a bad
/// connection. The gate must time out, not spin forever.
class _HangingFirestore extends FirestoreService {
  @override
  Future<bool> isAdmin(String uid) => Completer<bool>().future;
}

/// Firestore that fails the first check, then works. Proves
/// the Try again button runs the check again.
class _FailOnceFirestore extends FirestoreService {
  bool _failed = false;
  bool adminGranted = false;

  @override
  Future<bool> isAdmin(String uid) async {
    if (!_failed) {
      _failed = true;
      throw StateError('UNAVAILABLE');
    }
    adminGranted = true;
    return true;
  }

  @override
  Stream<List<Map<String, dynamic>>> watchDocs(String collection,
          {int limit = 100, String? whereField, Object? whereValue}) =>
      Stream<List<Map<String, dynamic>>>.value(
        <Map<String, dynamic>>[],
      );
}

void main() {
  group('Admin gate after Google sign in', () {
    testWidgets('shows an error when the access check fails',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        DharmGuruAdminApp(
          showSplash: false,
          authService: _GoogleAuth(),
          firestoreService: _ReadFailsFirestore(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Could not open the admin panel.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Could not check your admin access'),
        findsOneWidget,
      );
      expect(find.byType(mui.CircularProgressIndicator), findsNothing);
    });

    testWidgets('times out instead of spinning forever on a stalled read',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        DharmGuruAdminApp(
          showSplash: false,
          authService: _GoogleAuth(),
          firestoreService: _HangingFirestore(),
        ),
      );
      await tester.pump();
      expect(find.byType(mui.CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 21));
      await tester.pump();
      expect(
        find.text('Could not open the admin panel.'),
        findsOneWidget,
      );
      expect(find.textContaining('timed out'), findsOneWidget);
      expect(find.byType(mui.CircularProgressIndicator), findsNothing);
    });

    testWidgets('Try again runs the check again and lets the owner in',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        DharmGuruAdminApp(
          showSplash: false,
          authService: _GoogleAuth(),
          firestoreService: _FailOnceFirestore(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Could not open the admin panel.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Users'), findsOneWidget);
      expect(find.text('Astrologers'), findsOneWidget);
    });

    testWidgets('a signed in account with no slot sees the denied screen',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        DharmGuruAdminApp(
          showSplash: false,
          authService: _GoogleAuth(),
          firestoreService: _ReadFailsFirestoreDenied(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('You do not have admin access.'),
        findsOneWidget,
      );
      expect(find.text('Users'), findsNothing);
    });
  });
}

/// Firestore that answers the access check with false: the
/// uid holds no slot, so the gate denies it.
class _ReadFailsFirestoreDenied extends FirestoreService {
  @override
  Future<bool> isAdmin(String uid) async => false;
}
