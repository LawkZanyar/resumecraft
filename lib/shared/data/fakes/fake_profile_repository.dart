import 'dart:async';

import '../../domain/domain.dart';
import '../sample/sample_employer.dart';
import 'fake_stream.dart';

/// In-memory `users` documents, seeded with the two labeled sample accounts.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({bool seedSampleAccounts = true}) {
    if (!seedSampleAccounts) return;
    final created = DateTime(2026, 9, 1);
    _profiles[sampleSeekerId] = UserProfile(
      userId: sampleSeekerId,
      fullName: 'Sara Ahmed',
      email: 'sample@resumecraft.app',
      location: 'Erbil, Iraq',
      createdAt: created,
    );
    _profiles[sampleEmployerId] = UserProfile(
      userId: sampleEmployerId,
      role: UserRole.employer,
      fullName: sampleEmployerName,
      email: 'employer@resumecraft.app',
      location: 'Erbil, Iraq',
      companyName: sampleCompanyName,
      companyLocation: 'Erbil, Iraq',
      companyDescription: 'A made-up HR technology company used for demos.',
      createdAt: created,
    );
  }

  final Map<String, UserProfile> _profiles = {};
  final StreamController<void> _changes = StreamController.broadcast();

  @override
  Stream<UserProfile?> watchProfile(String userId) =>
      watchWithInitial(() => _profiles[userId], _changes.stream);

  @override
  Future<Result<void>> saveProfile(UserProfile profile) async {
    _profiles[profile.userId] = profile;
    _changes.add(null);
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> deleteProfile(String userId) async {
    _profiles.remove(userId);
    _changes.add(null);
    return const Result.ok(null);
  }
}
