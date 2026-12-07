import 'package:dharm_guru_shrinkhala/services/firestore_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phase 18, test IDs NEG-01 to NEG-04. Negative tests for
/// the admin gate and ownership. NEG-03 used to pin a real
/// defect: the seeded admin email passed isAdminUser with no
/// admins document at all. The slot based gate removed that
/// behaviour entirely: isAdmin reads only the two fixed slot
/// documents, and the seeded account and its email fallback
/// are deleted. NEG-03 now pins the fix instead of the defect.
void main() {
  group('Admin gate negative tests', () {
    test('NEG-01 a uid with no slot document is not an admin', () async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      final FirestoreService service = FirestoreService(firestore: fake);
      expect(await service.isAdmin('nobody'), isFalse);
    });

    test('NEG-02 a slot with role member is not an admin', () async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      final FirestoreService service = FirestoreService(firestore: fake);
      await fake.collection('admins').doc('slot1').set(<String, Object?>{
        'uid': 'u1',
        'role': 'member',
        'email': 'u1@example.com',
      });
      expect(await service.isAdmin('u1'), isFalse);
    });

    test('NEG-03 FIXED: the old seeded admin email passes nothing '
        'with no slot document', () async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      final FirestoreService service = FirestoreService(firestore: fake);
      expect(await service.isAdmin('seed-uid'), isFalse);
    });

    test('NEG-04 a slot with role owner passes the doc based check', () async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      final FirestoreService service = FirestoreService(firestore: fake);
      await fake.collection('admins').doc('slot1').set(<String, Object?>{
        'uid': 'owner1',
        'role': 'owner',
        'email': 'owner@example.com',
      });
      expect(await service.isAdmin('owner1'), isTrue);
      expect(await service.isAdmin('someone-else'), isFalse);
    });

    test(
      'NEG-05 a slot document for another uid does not grant access',
      () async {
        final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
        final FirestoreService service = FirestoreService(firestore: fake);
        await fake.collection('admins').doc('slot2').set(<String, Object?>{
          'uid': 'owner2',
          'role': 'owner',
          'email': 'owner2@example.com',
        });
        expect(await service.isAdmin('owner2'), isTrue);
        expect(await service.isAdmin('owner1'), isFalse);
      },
    );
  });
}
