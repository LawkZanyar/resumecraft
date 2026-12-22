import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mvvm/action_view_model.dart';
import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';

/// Company details of an employer account (name, location, description).
/// The logo is the account's profile picture.
class CompanyProfileViewModel extends ActionViewModel {
  Future<bool> save({
    required UserProfile profile,
    required String companyName,
    required String companyLocation,
    required String companyDescription,
  }) => run(
    () => ref
        .read(profileRepositoryProvider)
        .saveProfile(
          profile.copyWith(
            companyName: companyName.trim(),
            companyLocation: companyLocation.trim(),
            companyDescription: companyDescription.trim(),
          ),
        ),
  );
}

final companyProfileViewModelProvider =
    NotifierProvider.autoDispose<CompanyProfileViewModel, AsyncValue<void>>(
      CompanyProfileViewModel.new,
    );

/// The profile shown and edited on the company screen.
final companyProfileProvider = Provider.autoDispose<AsyncValue<UserProfile?>>(
  (ref) => ref.watch(currentProfileProvider),
);
