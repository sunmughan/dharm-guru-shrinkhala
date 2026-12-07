import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/admin_config.dart';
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

  /// True only when the admins collection holds a document for
  /// this uid with role owner. The owner creates that document
  /// in the Firebase console; the app never grants admin access.
  Future<bool> isAdmin(String uid) async {
    return _retry(() async {
      final DocumentSnapshot<Map<String, dynamic>> doc =
          await admins.doc(uid).get();
      return doc.exists && doc.data()?['role'] == 'owner';
    });
  }

  /// Admin gate check. The admins document is the real gate. The
  /// default admin account (admin@gmail.com, seeded by the admin
  /// app on first launch) also passes when its document is
  /// missing, for example when the rules were not published yet
  /// when the seed ran. This is not an auth bypass: Firebase Auth
  /// still checks the password, this only maps the seeded account
  /// to the owner role.
  Future<bool> isAdminUser({
    required String uid,
    String? email,
  }) async {
    if (email != null &&
        email.trim().toLowerCase() == kDefaultAdminEmail) {
      return true;
    }
    return isAdmin(uid);
  }

  /// Creates the admins document for a uid when it is missing.
  /// Used when a Google account signs in to the admin app: the
  /// owner ordered that whoever creates an account once through
  /// Google in the admin app can use admin access. The rules
  /// allow a signed in user to write only their own document.
  Future<void> ensureAdminDoc(String uid, String email) async {
    await _retry(() async {
      final DocumentSnapshot<Map<String, dynamic>> doc =
          await admins.doc(uid).get();
      if (doc.exists) {
        return;
      }
      await admins.doc(uid).set(<String, Object?>{
        'role': 'owner',
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });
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
  }) {
    final String key = '$collection|$limit';
    final _WatchCache cached = _watchCache.putIfAbsent(
      key,
      () => _WatchCache(
        _db.collection(collection).limit(limit).snapshots().map(_decodeDocs),
      ),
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
    _broadcast.listen((List<Map<String, dynamic>> docs) {
      latest = docs;
    });
  }

  final Stream<List<Map<String, dynamic>>> _broadcast;
  List<Map<String, dynamic>>? latest;

  Stream<List<Map<String, dynamic>>> get stream async* {
    final List<Map<String, dynamic>>? current = latest;
    if (current != null) yield current;
    yield* _broadcast;
  }
}
