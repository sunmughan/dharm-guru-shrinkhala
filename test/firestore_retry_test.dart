import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dharm_guru_shrinkhala/core/performance.dart';
import 'package:dharm_guru_shrinkhala/services/firestore_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phase 17. The retry predicate decides what a Firestore
/// retry is allowed to repeat. A denied write must fail once
/// and fast, never three times against the rules.
void main() {
  group('isTransientFirestoreError', () {
    test('RET-10 retries unavailable and deadline exceeded', () {
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'unavailable',
          ),
        ),
        isTrue,
      );
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'deadline-exceeded',
          ),
        ),
        isTrue,
      );
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'aborted',
          ),
        ),
        isTrue,
      );
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'internal',
          ),
        ),
        isTrue,
      );
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'resource-exhausted',
          ),
        ),
        isTrue,
      );
    });

    test('RET-11 never retries a denied write or a bad call', () {
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
        isFalse,
      );
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'not-found',
          ),
        ),
        isFalse,
      );
      expect(
        isTransientFirestoreError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'invalid-argument',
          ),
        ),
        isFalse,
      );
      expect(isTransientFirestoreError(ArgumentError('bug')), isFalse);
      expect(isTransientFirestoreError(StateError('state')), isFalse);
    });

    test('RET-12 retries a flaky read, then returns its value', () async {
      int attempts = 0;
      final String value = await BackoffRetry.run(
        () async {
          attempts++;
          if (attempts < 3) {
            throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'unavailable',
            );
          }
          return 'ok';
        },
        shouldRetry: isTransientFirestoreError,
        delay: Duration.zero,
      );
      expect(value, 'ok');
      expect(attempts, 3);
    });

    test('RET-13 a denied write fails on the first attempt', () async {
      int attempts = 0;
      await expectLater(
        BackoffRetry.run(
          () async {
            attempts++;
            throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            );
          },
          shouldRetry: isTransientFirestoreError,
          delay: Duration.zero,
        ),
        throwsA(isA<FirebaseException>()),
      );
      expect(attempts, 1);
    });
  });
}
