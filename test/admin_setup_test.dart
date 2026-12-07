import 'package:dharm_guru_shrinkhala/services/firestore_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// Slot claim and cap tests for the admin setup flow. The
/// admins collection holds exactly two fixed documents,
/// slot1 and slot2; a third registration has nowhere to
/// write. The invite code itself is never stored: only its
/// SHA-256 hash lives in admin_config/setup.
void main() {
  group('Admin setup slots', () {
    Future<FirestoreService> _serviceWithConfig() async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      await fake.collection('admin_config').doc('setup').set(
        <String, Object?>{
          'codeHash': adminInviteCodeHash('test-code-123'),
          'allowedEmails': <String>[
            'sunmughan@gmail.com',
            'ojhahans@gmail.com',
          ],
        },
      );
      return FirestoreService(firestore: fake);
    }

    test('hash is the SHA-256 hex of the code, and nothing else', () {
      expect(
        adminInviteCodeHash('test-code-123'),
        'd1ed18a1afcf765b5b85a4306279930c416b766cc27e87bc9a6fc503244f16a5',
      );
      expect(adminInviteCodeHash('test-code-123').length, 64);
      expect(
        adminInviteCodeHash('test-code-124'),
        isNot(adminInviteCodeHash('test-code-123')),
      );
    });

    test('setup reads the config hash, the allowlist and free slots',
        () async {
      final FirestoreService service = await _serviceWithConfig();
      final AdminSetup setup = await service.getAdminSetup();
      expect(setup.codeHash, adminInviteCodeHash('test-code-123'));
      expect(
        setup.allowedEmails,
        <String>['sunmughan@gmail.com', 'ojhahans@gmail.com'],
      );
      expect(setup.slot1Free, isTrue);
      expect(setup.slot2Free, isTrue);
    });

    test('setup with no config document reports a null hash', () async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      final FirestoreService service = FirestoreService(firestore: fake);
      final AdminSetup setup = await service.getAdminSetup();
      expect(setup.codeHash, isNull);
      expect(setup.allowedEmails, isEmpty);
      expect(setup.slot1Free, isTrue);
      expect(setup.slot2Free, isTrue);
    });

    test('first claim takes slot1, second takes slot2, third fails',
        () async {
      final FirestoreService service = await _serviceWithConfig();
      expect(
        await service.claimAdminSlot(
          uid: 'uid-one',
          email: 'sunmughan@gmail.com',
        ),
        'slot1',
      );
      expect(
        await service.claimAdminSlot(
          uid: 'uid-two',
          email: 'ojhahans@gmail.com',
        ),
        'slot2',
      );
      expect(
        () async => service.claimAdminSlot(
          uid: 'uid-three',
          email: 'someone@example.com',
        ),
        throwsStateError,
      );
      expect(await service.isAdmin('uid-one'), isTrue);
      expect(await service.isAdmin('uid-two'), isTrue);
      expect(await service.isAdmin('uid-three'), isFalse);
    });

    test('a claimed slot holds uid, email and role owner', () async {
      final FakeFirebaseFirestore fake = FakeFirebaseFirestore();
      final FirestoreService service = FirestoreService(firestore: fake);
      await service.claimAdminSlot(
        uid: 'uid-one',
        email: 'sunmughan@gmail.com',
      );
      final Map<String, dynamic>? doc =
          await service.getDoc('admins', 'slot1');
      expect(doc?['uid'], 'uid-one');
      expect(doc?['email'], 'sunmughan@gmail.com');
      expect(doc?['role'], 'owner');
      expect(doc?['createdAt'], isNotNull);
    });

    test('setup reports a taken slot as not free', () async {
      final FirestoreService service = await _serviceWithConfig();
      await service.claimAdminSlot(
        uid: 'uid-one',
        email: 'sunmughan@gmail.com',
      );
      final AdminSetup setup = await service.getAdminSetup();
      expect(setup.slot1Free, isFalse);
      expect(setup.slot2Free, isTrue);
    });

    test('revoking a slot frees it for the next claim', () async {
      final FirestoreService service = await _serviceWithConfig();
      await service.claimAdminSlot(
        uid: 'uid-one',
        email: 'sunmughan@gmail.com',
      );
      await service.deleteDoc('admins', 'slot1');
      expect(await service.isAdmin('uid-one'), isFalse);
      expect(
        await service.claimAdminSlot(
          uid: 'uid-three',
          email: 'ojhahans@gmail.com',
        ),
        'slot1',
      );
      expect(await service.isAdmin('uid-three'), isTrue);
    });

    test('changing the invite code stores only the new hash', () async {
      final FirestoreService service = await _serviceWithConfig();
      await service.updateInviteCodeHash(
        adminInviteCodeHash('new-code-456'),
      );
      final AdminSetup setup = await service.getAdminSetup();
      expect(setup.codeHash, adminInviteCodeHash('new-code-456'));
      expect(setup.codeHash, isNot(adminInviteCodeHash('test-code-123')));
    });
  });
}
