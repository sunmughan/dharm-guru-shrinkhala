import 'dart:async';

import 'package:dharm_guru_shrinkhala/screens/user_modules.dart';
import 'package:dharm_guru_shrinkhala/services/auth_service.dart';
import 'package:dharm_guru_shrinkhala/services/firestore_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestAuth extends AuthService {
  @override
  String? get currentUserId => 'user1';
}

/// Fake that honours the where clause, like the real service:
/// a filtered watch only returns the matching documents.
class _WhereFirestore extends FirestoreService {
  _WhereFirestore(this.docs, {this.failConsultations = false});

  final List<Map<String, dynamic>> docs;
  final bool failConsultations;

  @override
  Stream<List<Map<String, dynamic>>> watchDocs(
    String collection, {
    int limit = 100,
    String? whereField,
    Object? whereValue,
  }) {
    if (failConsultations && collection == 'consultations') {
      return Stream<List<Map<String, dynamic>>>.error(
        Exception('permission-denied'),
      );
    }
    if (collection != 'consultations') {
      return Stream<List<Map<String, dynamic>>>.value(
        <Map<String, dynamic>>[],
      );
    }
    final List<Map<String, dynamic>> filtered = whereField == null
        ? docs
        : docs
              .where((Map<String, dynamic> d) => d[whereField] == whereValue)
              .toList();
    return Stream<List<Map<String, dynamic>>>.value(filtered);
  }
}

void main() {
  group('My Bookings loads only the signed in user bookings', () {
    test('watchDocs with a userId filter returns only that user docs',
        () async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      final FirestoreService service = FirestoreService(firestore: fake);
      await service.saveDoc(
        'consultations',
        'mine',
        <String, Object?>{
          'userId': 'user1',
          'astrologerName': 'Hans Ojha',
          'status': 'requested',
        },
        isNew: true,
      );
      await service.saveDoc(
        'consultations',
        'theirs',
        <String, Object?>{
          'userId': 'user2',
          'astrologerName': 'Hans Ojha',
          'status': 'requested',
        },
        isNew: true,
      );

      final List<Map<String, dynamic>> mine = await service
          .watchDocs(
            'consultations',
            whereField: 'userId',
            whereValue: 'user1',
          )
          .first;
      expect(mine.map((Map<String, dynamic> d) => d['id']), <String>['mine']);

      final List<Map<String, dynamic>> theirs = await service
          .watchDocs(
            'consultations',
            whereField: 'userId',
            whereValue: 'user2',
          )
          .first;
      expect(
        theirs.map((Map<String, dynamic> d) => d['id']),
        <String>['theirs'],
      );
    });

    testWidgets('shows the user booking instead of spinning forever',
        (WidgetTester tester) async {
      final _WhereFirestore firestore = _WhereFirestore(
        <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'b1',
            'userId': 'user1',
            'astrologerName': 'Hans Ojha',
            'mode': 'chat',
            'date': '2026-12-08',
            'time': '10:00',
            'status': 'requested',
          },
          <String, dynamic>{
            'id': 'b2',
            'userId': 'user2',
            'astrologerName': 'Hans Ojha',
            'mode': 'chat',
            'date': '2026-12-08',
            'time': '11:00',
            'status': 'requested',
          },
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MyBookingsScreen(
            firestore: firestore,
            authService: _TestAuth(),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Hans Ojha'), findsWidgets);
      expect(find.text('Write a review'), findsOneWidget);
    });

    testWidgets('shows a clean empty state with no bookings',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MyBookingsScreen(
            firestore: _WhereFirestore(<Map<String, dynamic>>[]),
            authService: _TestAuth(),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('No bookings yet'), findsOneWidget);
    });

    testWidgets('shows the error state instead of spinning forever',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MyBookingsScreen(
            firestore: _WhereFirestore(
              <Map<String, dynamic>>[],
              failConsultations: true,
            ),
            authService: _TestAuth(),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Bookings could not be loaded.'), findsOneWidget);
    });
  });
}
