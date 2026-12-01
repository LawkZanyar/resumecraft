import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/profile/data/avatar_service.dart';
import 'package:resumecraft/features/profile/data/profile_providers.dart';
import 'package:resumecraft/features/profile/presentation/viewmodels/profile_view_models.dart';
import 'package:resumecraft/features/profile/presentation/views/profile_screen.dart';
import 'package:resumecraft/features/profile/presentation/widgets/profile_avatar.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';
import 'package:resumecraft/shared/domain/domain.dart';

import '../../helpers/test_app.dart';

/// A large photo full of noise, which compresses badly on purpose.
Uint8List noisyPhoto(int w, int h) {
  final rnd = Random(7);
  final image = img.Image(width: w, height: h);
  for (final p in image) {
    p
      ..r = rnd.nextInt(256)
      ..g = rnd.nextInt(256)
      ..b = rnd.nextInt(256);
  }
  return img.encodeJpg(image, quality: 95);
}

class _Picker implements PhotoPicker {
  _Picker(this.bytes);
  final Uint8List? bytes;

  @override
  Future<Uint8List?> pick(AvatarSource source) async => bytes;
}

void main() {
  group('AvatarService', () {
    test('crops to a square and stays under 100 KB, even for a noisy photo', () {
      final service = AvatarService(_Picker(null));
      final r = service.process(noisyPhoto(1600, 900));
      final bytes = base64Decode(r.unwrap());
      expect(bytes.length, lessThanOrEqualTo(100 * 1024));
      final out = img.decodeJpg(bytes)!;
      expect(out.width, out.height);
      expect(out.width, lessThanOrEqualTo(320));
    });

    test('rejects files that are not images', () {
      final r = AvatarService(_Picker(null)).process(Uint8List.fromList([1, 2, 3]));
      expect(r.failureOrNull?.kind, FailureKind.validation);
    });

    test('a cancelled pick is not an error', () async {
      final r = await AvatarService(_Picker(null)).pickAvatar(AvatarSource.gallery);
      expect(r.isOk, isTrue);
      expect(r.valueOrNull, isNull);
    });

    test('preset ids round-trip', () {
      expect(AvatarPresets.indexOf(AvatarPresets.id(3)), 3);
      expect(AvatarPresets.indexOf('preset:99'), isNull);
      expect(AvatarPresets.indexOf('abc'), isNull);
    });
  });

  group('EditProfileViewModel', () {
    Future<ProviderContainer> signedIn(Uint8List? photo) async {
      final c = ProviderContainer(
        overrides: [
          ...await baseOverrides(),
          photoPickerProvider.overrideWithValue(_Picker(photo)),
        ],
      );
      addTearDown(c.dispose);
      // Riverpod pauses providers nobody listens to; keep the profile active.
      final profile = c.listen(currentProfileProvider, (_, _) {});
      addTearDown(profile.close);
      await signInSample(c);
      for (var i = 0; i < 50 && c.read(currentProfileProvider).value == null; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      return c;
    }

    test('a gallery photo is processed and saved as base64', () async {
      final c = await signedIn(noisyPhoto(400, 600));
      final sub = c.listen(editProfileViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final ok = await c
          .read(editProfileViewModelProvider.notifier)
          .pickPhoto(AvatarSource.gallery);
      expect(ok, isTrue);
      final saved = await c.read(profileRepositoryProvider).watchProfile('sample-user').first;
      expect(saved!.profileImage!.length, greaterThan(1000));
    });

    test('presets and removal are saved', () async {
      final c = await signedIn(null);
      final sub = c.listen(editProfileViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final vm = c.read(editProfileViewModelProvider.notifier);
      await vm.choosePreset(2);
      var p = await c.read(profileRepositoryProvider).watchProfile('sample-user').first;
      expect(p!.profileImage, 'preset:2');
      await Future<void>.delayed(Duration.zero);
      await vm.removeAvatar();
      p = await c.read(profileRepositoryProvider).watchProfile('sample-user').first;
      expect(p!.profileImage, isNull);
    });
  });

  group('ProfileScreen', () {
    testWidgets('a job seeker sees AI consent and no company section', (tester) async {
      final c = await pumpScreen(tester, const ProfileScreen());
      await signInSample(c);
      await tester.pumpAndSettle();
      expect(find.text('Sara Ahmed'), findsOneWidget);
      expect(find.text('Job seeker'), findsOneWidget);
      expect(find.text('AI data consent'), findsOneWidget);
      expect(find.text('Company details'), findsNothing);
    });

    testWidgets('an employer sees the company details link', (tester) async {
      final c = await pumpScreen(tester, const ProfileScreen());
      await c
          .read(authRepositoryProvider)
          .signIn(
            email: FakeAuthRepository.sampleEmployerEmail,
            password: FakeAuthRepository.samplePassword,
          );
      await tester.pumpAndSettle();
      expect(find.text('Employer'), findsOneWidget);
      expect(find.text('Company details'), findsOneWidget);
      expect(find.text('Nova Tech HR (Sample)'), findsOneWidget);
      expect(find.text('AI data consent'), findsNothing);
    });
  });

  testWidgets('ProfileAvatar shows a preset icon or initials', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            ProfileAvatar(name: 'Sara Ahmed', image: 'preset:1'),
            ProfileAvatar(name: 'Sara Ahmed'),
          ],
        ),
      ),
    );
    expect(find.byIcon(Icons.rocket_launch_rounded), findsOneWidget);
    expect(find.text('SA'), findsOneWidget);
  });
}
