import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';

import '../core/performance.dart';

/// True only for Firestore failures that a retry can fix: the
/// service is briefly unavailable, a deadline passed, a
/// transaction aborted, or the backend is overloaded. A denied
/// write, a missing document, a bad argument and every other
/// error are permanent, so retrying them would only delay the
/// real error and, for a denied write, hammer the rules.
/// Streams are not retried here: a failed listener is a
/// connection problem for the StreamBuilder to surface.
bool isTransientFirestoreError(Object error) {
  if (error is! FirebaseException) return false;
  return <String>{
    'unavailable',
    'deadline-exceeded',
    'aborted',
    'internal',
    'resource-exhausted',
  }.contains(error.code);
}

/// SHA-256 hex of the admin invite code. The code itself is
/// never stored: only this hash lives in admin_config/setup,
/// and the setup screen compares hashes when the code is
/// entered.
String adminInviteCodeHash(String code) {
  return sha256.convert(utf8.encode(code)).toString();
}

/// Admin setup state, read from admin_config/setup and the two
/// admin slots. codeHash is null when the console setup was
/// never done, so the setup screen says so instead of opening
/// a registration that could never pass the rules.
typedef AdminSetup = ({
  List<String> allowedEmails,
  String? codeHash,
  bool slot1Free,
  bool slot2Free,
});

/// Firestore access. All data is plain maps, so admin and user
/// screens share the same shapes. No real data is seeded here.
/// The owner writes content from the admin app; the user app
/// only reads published content.
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore}) : _firestore = firestore;

  // Nullable on purpose: tests subclass this service and override
  // the methods below, so FirebaseFirestore.instance is never
  // touched when no real firestore object is passed in.
  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  /// One shot reads and writes retry transient failures only,
  /// through [isTransientFirestoreError]. Three attempts,
  /// 200ms then 400ms apart.
  Future<T> _retry<T>(Future<T> Function() work) =>
      BackoffRetry.run(work, shouldRetry: isTransientFirestoreError);

  CollectionReference<Map<String, dynamic>> get users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get horoscopes =>
      _db.collection('horoscopes');

  CollectionReference<Map<String, dynamic>> get astrologers =>
      _db.collection('astrologers');

  CollectionReference<Map<String, dynamic>> get panchang =>
      _db.collection('panchang');

  CollectionReference<Map<String, dynamic>> get admins =>
      _db.collection('admins');

  CollectionReference<Map<String, dynamic>> get payments =>
      _db.collection('payments');

  CollectionReference<Map<String, dynamic>> get notifications =>
      _db.collection('notifications');

  CollectionReference<Map<String, dynamic>> get chats =>
      _db.collection('chats');

  CollectionReference<Map<String, dynamic>> get moderation =>
      _db.collection('moderation');

  CollectionReference<Map<String, dynamic>> get auditLogs =>
      _db.collection('audit_logs');

  /// Writes one audit log entry for an admin action. Owner
  /// only by rules. The entry records who acted, what action
  /// ran, which record it touched, and a short detail.
  Future<void> logAudit({
    required String actor,
    required String action,
    required String target,
    required String detail,
  }) async {
    await _retry(() async {
      await auditLogs
          .doc(DateTime.now().millisecondsSinceEpoch.toString())
          .set(
        <String, Object?>{
          'actor': actor,
          'action': action,
          'target': target,
          'detail': detail,
          'status': 'recorded',
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    });
  }

  /// True only when one of the two admin slots holds a
  /// document for this uid with role owner. There are no
  /// other admin documents: the two fixed slots are the cap.
  Future<bool> isAdmin(String uid) async {
    return _retry(() async {
      final DocumentSnapshot<Map<String, dynamic>> slot1 =
          await admins.doc('slot1').get();
      if (_isOwnerSlot(slot1, uid)) {
        return true;
      }
      final DocumentSnapshot<Map<String, dynamic>> slot2 =
          await admins.doc('slot2').get();
      return _isOwnerSlot(slot2, uid);
    });
  }

  bool _isOwnerSlot(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String uid,
  ) {
    final Map<String, dynamic>? data = doc.data();
    return doc.exists &&
        data != null &&
        data['uid'] == uid &&
        data['role'] == 'owner';
  }

  /// Reads the admin setup config and both slots. The config
  /// document is seeded once from the Firebase console with
  /// the invite code hash and the two allowlisted emails.
  Future<AdminSetup> getAdminSetup() async {
    return _retry(() async {
      final DocumentSnapshot<Map<String, dynamic>> config =
          await _db.collection('admin_config').doc('setup').get();
      final DocumentSnapshot<Map<String, dynamic>> slot1 =
          await admins.doc('slot1').get();
      final DocumentSnapshot<Map<String, dynamic>> slot2 =
          await admins.doc('slot2').get();
      final List<Object?> rawEmails =
          config.data()?['allowedEmails'] as List? ?? <Object?>[];
      final List<String> allowed = <String>[
        for (final Object? email in rawEmails)
          if (email is String) email.toLowerCase(),
      ];
      return (
        allowedEmails: allowed,
        codeHash: config.data()?['codeHash'] as String?,
        slot1Free: !slot1.exists,
        slot2Free: !slot2.exists,
      );
    });
  }

  /// Claims a free admin slot for a new admin account, in a
  /// transaction so two sign ups at once cannot take the same
  /// slot. Returns the slot id claimed. Throws StateError
  /// when both slots are already taken. The caller checks the
  /// invite code and the email allowlist first; the Firestore
  /// rules check them again on the write.
  Future<String> claimAdminSlot({
    required String uid,
    required String email,
  }) async {
    return _retry(() async {
      return _db.runTransaction((Transaction transaction) async {
        final Map<String, Object?> record = <String, Object?>{
          'uid': uid,
          'email': email,
          'role': 'owner',
          'createdAt': FieldValue.serverTimestamp(),
        };
        final DocumentReference<Map<String, dynamic>> slot1Ref =
            admins.doc('slot1');
        final DocumentSnapshot<Map<String, dynamic>> slot1 =
            await transaction.get(slot1Ref);
        if (!slot1.exists) {
          transaction.set(slot1Ref, record);
          return 'slot1';
        }
        final DocumentReference<Map<String, dynamic>> slot2Ref =
            admins.doc('slot2');
        final DocumentSnapshot<Map<String, dynamic>> slot2 =
            await transaction.get(slot2Ref);
        if (!slot2.exists) {
          transaction.set(slot2Ref, record);
          return 'slot2';
        }
        throw StateError('Both admin slots are taken.');
      });
    });
  }

  /// Stores a new invite code hash in the setup config. Only
  /// an owner can write it, by rules.
  Future<void> updateInviteCodeHash(String hash) async {
    await _retry(() async {
      await _db.collection('admin_config').doc('setup').set(
        <String, Object?>{'codeHash': hash},
        SetOptions(merge: true),
      );
    });
  }

  /// The signed in user profile document, or null when the user
  /// has not completed a profile yet. The map carries its
  /// document id under 'id'.
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    return _retry(() async {
      final DocumentSnapshot<Map<String, dynamic>> doc =
          await users.doc(uid).get();
      if (!doc.exists) {
        return null;
      }
      final Map<String, dynamic> base = <String, dynamic>{
        'id': uid,
        ...?doc.data(),
      };
      final String? activeId = base['activeBirthProfileId'] as String?;
      if (activeId != null && activeId.isNotEmpty) {
        final DocumentSnapshot<Map<String, dynamic>> activeDoc =
            await _db.collection('users/$uid/birth_profiles').doc(activeId).get();
        if (activeDoc.exists && activeDoc.data() != null) {
          final Map<String, dynamic> ap = activeDoc.data()!;
          for (final String key in <String>[
            'name',
            'dateOfBirth',
            'timeOfBirth',
            'placeOfBirth',
            'latitude',
            'longitude',
            'rashi',
            'nakshatra',
            'tithiAtBirth',
          ]) {
            if (ap[key] != null) {
              base[key] = ap[key];
            }
          }
        }
      }
      return base;
    });
  }

  /// Live list of documents in a collection, each map carrying
  /// its document id under 'id'. Sorted client side by createdAt
  /// descending, documents without one last, so old documents
  /// are never hidden by a server side orderBy.
  ///
  /// Lag fix: one shared listener per collection path, capped
  /// at [limit] documents. Before this, every StreamBuilder
  /// built a fresh snapshots() stream, so every rebuild
  /// re-listened and re-downloaded the whole collection, and
  /// the five tab screens each held their own live copy. A new
  /// listener now replays the latest list at once.
  /// shortcut: limit without orderBy returns an arbitrary slice
  /// once a collection passes the limit; add an orderBy on
  /// createdAt for a collection that grows past it.
  final Map<String, _WatchCache> _watchCache = <String, _WatchCache>{};

  Stream<List<Map<String, dynamic>>> watchDocs(
    String collection, {
    int limit = 100,
    String? whereField,
    Object? whereValue,
  }) {
    // A where clause is part of the cache key: two callers
    // asking for different slices must not share one listener.
    // My Bookings passes userId == uid, because the rules only
    // let a user read their own consultations: a whole
    // collection query is denied, and a denied stream used to
    // leave the screen on an endless spinner.
    final String key =
        '$collection|$limit|${whereField ?? ''}|${whereValue ?? ''}';
    final _WatchCache cached = _watchCache.putIfAbsent(
      key,
      () {
        Query<Map<String, dynamic>> query =
            _db.collection(collection).limit(limit);
        if (whereField != null) {
          query = query.where(whereField, isEqualTo: whereValue);
        }
        return _WatchCache(query.snapshots().map(_decodeDocs));
      },
    );
    return cached.stream;
  }

  static List<Map<String, dynamic>> _decodeDocs(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    final List<Map<String, dynamic>> docs =
        snap.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) {
      return <String, dynamic>{'id': d.id, ...d.data()};
    }).toList();
    docs.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
      final Timestamp? at = a['createdAt'] as Timestamp?;
      final Timestamp? bt = b['createdAt'] as Timestamp?;
      if (at == null && bt == null) return 0;
      if (at == null) return 1;
      if (bt == null) return -1;
      return bt.compareTo(at);
    });
    return docs;
  }

  /// One page of documents, newest first by createdAt, at most
  /// [limit] documents. Pass the [lastId] returned by the
  /// previous page to fetch the next page. This is the paged
  /// read admin lists must use: watchDocs streams the whole
  /// collection with no limit, which grows without bound as
  /// users, chats and payments accumulate.
  ///
  /// The cursor is the createdAt value of the last document,
  /// not a document snapshot: the in memory Firestore used by
  /// tests does not page startAfterDocument correctly with a
  /// descending orderBy, and a value cursor behaves the same in
  /// the fake and in real Firestore.
  ///
  /// shortcut: documents without a createdAt field are never
  /// returned by a paged read, and two documents that share
  /// the exact same createdAt value can be skipped at a page
  /// boundary. saveDoc always stamps createdAt on new
  /// documents, so this only bites hand written documents.
  Future<({List<Map<String, dynamic>> docs, String? lastId})> getDocsPaged(
    String collection, {
    int limit = 25,
    String? startAfterId,
  }) async {
    return _retry(() async {
      Query<Map<String, dynamic>> query = _db.collection(collection);
      if (startAfterId != null) {
        final DocumentSnapshot<Map<String, dynamic>> cursor = await _db
            .collection(collection)
            .doc(startAfterId)
            .get();
        final Timestamp? at = cursor.data()?['createdAt'] as Timestamp?;
        if (at != null) {
          query = query.where('createdAt', isLessThan: at);
        }
      }
      query = query.orderBy('createdAt', descending: true).limit(limit);
      final QuerySnapshot<Map<String, dynamic>> snap = await query.get();
      final List<Map<String, dynamic>> docs = snap.docs.map((
        QueryDocumentSnapshot<Map<String, dynamic>> d,
      ) {
        return <String, dynamic>{'id': d.id, ...d.data()};
      }).toList();
      return (
        docs: docs,
        lastId: docs.isEmpty ? null : docs.last['id'] as String?,
      );
    });
  }

  /// One document by id, or null when it does not exist.
  /// The map carries its document id under 'id'.
  Future<Map<String, dynamic>?> getDoc(
    String collection,
    String id,
  ) async {
    return _retry(() async {
      final DocumentSnapshot<Map<String, dynamic>> doc =
          await _db.collection(collection).doc(id).get();
      if (!doc.exists) {
        return null;
      }
      return <String, dynamic>{'id': id, ...?doc.data()};
    });
  }

  /// Adds a document with an auto id to a collection or a
  /// subcollection path such as chats/<id>/messages. Returns
  /// the new document id.
  Future<String> addDoc(
    String collection,
    Map<String, Object?> data,
  ) async {
    return _retry(() async {
      final DocumentReference<Map<String, dynamic>> ref =
          await _db.collection(collection).add(data);
      return ref.id;
    });
  }

  /// Creates or merges a document. New documents get a server
  /// createdAt timestamp; updates get updatedAt instead.
  Future<void> saveDoc(
    String collection,
    String id,
    Map<String, Object?> data, {
    bool isNew = false,
  }) async {
    final Map<String, Object?> body = <String, Object?>{...data};
    if (isNew) {
      body['createdAt'] = FieldValue.serverTimestamp();
    } else {
      body['updatedAt'] = FieldValue.serverTimestamp();
    }
    await _retry(() async {
      await _db
          .collection(collection)
          .doc(id)
          .set(body, SetOptions(merge: true));
    });
  }

  Future<void> deleteDoc(String collection, String id) async {
    await _retry(() async {
      await _db.collection(collection).doc(id).delete();
    });
  }

  Future<void> saveUserProfile({
    required String uid,
    required Map<String, Object?> data,
  }) async {
    await _retry(() async {
      final DocumentSnapshot<Map<String, dynamic>> existing =
          await users.doc(uid).get();
      final Map<String, Object?> body = <String, Object?>{...data};
      if (!existing.exists) {
        body['createdAt'] = FieldValue.serverTimestamp();
      } else {
        body['updatedAt'] = FieldValue.serverTimestamp();
      }
      await users.doc(uid).set(body, SetOptions(merge: true));
    });
  }
}

/// One live Firestore listener shared by every reader of
/// a collection path. The broadcast source starts on first
/// use; the latest list is kept so a reader that arrives
/// later, for example a StreamBuilder rebuilt after a tab
/// switch, gets data at once instead of waiting for the next
/// snapshot event.
class _WatchCache {
  _WatchCache(Stream<List<Map<String, dynamic>>> source)
      : _broadcast = source.asBroadcastStream() {
    _broadcast.listen(
      (List<Map<String, dynamic>> docs) {
        latest = docs;
        latestError = null;
      },
      // A failed source used to die silently here: the error
      // went to the zone, the broadcast closed, and every
      // reader that arrived later got an empty stream that
      // completed at once, so its StreamBuilder spun forever.
      // Keep the error and hand it to late readers instead.
      onError: (Object error, StackTrace stack) {
        latestError = error;
        latestErrorStack = stack;
      },
    );
  }

  final Stream<List<Map<String, dynamic>>> _broadcast;
  List<Map<String, dynamic>>? latest;
  Object? latestError;
  StackTrace? latestErrorStack;

  Stream<List<Map<String, dynamic>>> get stream async* {
    final List<Map<String, dynamic>>? current = latest;
    if (current != null) yield current;
    if (current == null && latestError != null) {
      Error.throwWithStackTrace(
        latestError!,
        latestErrorStack ?? StackTrace.empty,
      );
    }
    yield* _broadcast;
  }
}
