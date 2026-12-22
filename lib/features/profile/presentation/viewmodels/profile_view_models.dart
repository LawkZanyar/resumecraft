import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/theme_mode_controller.dart';
import '../../../../core/mvvm/action_view_model.dart';
import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../../auth/presentation/viewmodels/session_view_model.dart';
import '../../data/avatar_service.dart';
import '../../data/profile_providers.dart';

/// ViewModel of the Profile tab (both roles): the profile, AI consent and
/// sign-out.
class ProfileViewModel extends Notifier<AsyncValue<UserProfile?>> {
  @override
  AsyncValue<UserProfile?> build() => ref.watch(currentProfileProvider);

  void retry() => ref.invalidate(currentProfileProvider);

  Future<Result<void>> withdrawAiConsent() async {
    final p = state.value;
    if (p == null) return const Result.ok(null);
    return ref.read(profileRepositoryProvider).saveProfile(p.copyWith(clearAiConsent: true));
  }

  Future<void> signOut() => ref.read(sessionViewModelProvider.notifier).signOut();
}

final profileViewModelProvider =
    NotifierProvider.autoDispose<ProfileViewModel, AsyncValue<UserProfile?>>(ProfileViewModel.new);

/// ViewModel of the edit screen: name, location and the avatar.
class EditProfileViewModel extends ActionViewModel {
  UserProfile? get _latest => ref.read(currentProfileProvider).value;

  Future<bool> saveDetails({required String fullName, required String location}) {
    final p = _latest;
    if (p == null) return Future.value(false);
    return run(
      () => ref
          .read(profileRepositoryProvider)
          .saveProfile(p.copyWith(fullName: fullName.trim(), location: location.trim())),
    );
  }

  /// Takes or picks a photo, crops and compresses it, then saves it.
  /// Returns false when the user cancelled or something failed.
  Future<bool> pickPhoto(AvatarSource source) async {
    final p = _latest;
    if (p == null) return false;
    String? avatar;
    final ok = await run(() async {
      final r = await ref.read(avatarServiceProvider).pickAvatar(source);
      avatar = r.valueOrNull;
      if (!r.isOk || avatar == null) return r;
      return ref.read(profileRepositoryProvider).saveProfile(p.copyWith(profileImage: avatar));
    });
    return ok && avatar != null;
  }

  Future<bool> choosePreset(int index) {
    final p = _latest;
    if (p == null) return Future.value(false);
    return run(
      () => ref
          .read(profileRepositoryProvider)
          .saveProfile(p.copyWith(profileImage: AvatarPresets.id(index))),
    );
  }

  Future<bool> removeAvatar() {
    final p = _latest;
    if (p == null) return Future.value(false);
    return run(
      () => ref.read(profileRepositoryProvider).saveProfile(p.copyWith(clearProfileImage: true)),
    );
  }
}

final editProfileViewModelProvider =
    NotifierProvider.autoDispose<EditProfileViewModel, AsyncValue<void>>(EditProfileViewModel.new);

/// ViewModel of the appearance settings (light, dark or system theme).
class AppearanceViewModel extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(themeModeProvider);

  void setMode(ThemeMode mode) => ref.read(themeModeProvider.notifier).setMode(mode);
}

final appearanceViewModelProvider = NotifierProvider<AppearanceViewModel, ThemeMode>(
  AppearanceViewModel.new,
);
