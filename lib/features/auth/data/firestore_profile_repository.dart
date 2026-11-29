import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/domain/domain.dart';

/// `users/{userId}` documents in Cloud Firestore.
class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String id) => _db.collection('users').doc(id);

  @override
  Stream<UserProfile?> watchProfile(String userId) =>
      _doc(userId).snapshots().map((s) => s.exists ? UserProfile.fromMap(s.data()!) : null);

  /// Merges the profile fields. Device tokens are left out: they are added
  /// and removed one by one (arrayUnion) so two phones never overwrite each
  /// other.
  @override
  Future<Result<void>> saveProfile(UserProfile profile) => guard(
    () => _doc(profile.userId).set(profile.toMap()..remove('fcmTokens'), SetOptions(merge: true)),
    onError: (_) => const Failure.storage(),
  );

  @override
  Future<Result<void>> deleteProfile(String userId) => guard(() async {
    final saved = await _doc(userId).collection('savedJobs').get();
    final batch = _db.batch();
    for (final d in saved.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_doc(userId));
    await batch.commit();
  }, onError: (_) => const Failure.storage('Could not delete your profile.'));
}
