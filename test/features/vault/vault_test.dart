import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/core/permissions/permission_flow.dart';
import 'package:resumecraft/core/permissions/permission_service.dart';
import 'package:resumecraft/features/vault/data/biometric_service.dart';
import 'package:resumecraft/features/vault/data/encrypted_vault_repository.dart';
import 'package:resumecraft/features/vault/data/vault_crypto.dart';
import 'package:resumecraft/features/vault/data/vault_providers.dart';
import 'package:resumecraft/features/vault/data/vault_storage.dart';
import 'package:resumecraft/features/vault/presentation/views/vault_screen.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';

import '../../helpers/test_app.dart';

class FakeBiometrics implements BiometricService {
  FakeBiometrics(this.cap, this.result);
  final UnlockCapability cap;
  final UnlockResult result;
  int prompts = 0;

  @override
  Future<UnlockCapability> capability() async => cap;

  @override
  Future<UnlockResult> authenticate(String reason) async {
    prompts++;
    return result;
  }
}

class FakePermissions implements PermissionService {
  FakePermissions(this.current, this.afterRequest);
  PermissionStatus current;
  final PermissionStatus afterRequest;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<PermissionStatus> status(AppPermission p) async => current;

  @override
  Future<PermissionStatus> request(AppPermission p) async {
    requests++;
    return current = afterRequest;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

void main() {
  final resume = sampleResumes('u', DateTime(2026)).first;

  group('VaultCrypto', () {
    test('round trips and never stores plaintext', () async {
      final secrets = MemorySecretStore();
      final crypto = VaultCrypto(secrets, scope: 'u');
      final cipher = await crypto.encryptJson(resume.toMap());
      expect(utf8.decode(cipher, allowMalformed: true), isNot(contains('Sara Ahmed')));
      expect(secrets.values.keys.single, 'vault_key_v1_u');
      final back = await VaultCrypto(secrets, scope: 'u').decryptJson(cipher);
      expect((back! as Map)['title'], resume.title);
    });

    test('a different key cannot decrypt', () async {
      final cipher = await VaultCrypto(MemorySecretStore()).encryptJson({'a': 1});
      expect(() => VaultCrypto(MemorySecretStore()).decryptJson(cipher), throwsA(anything));
    });
  });

  group('EncryptedVaultRepository', () {
    test('saves versions in folders, opens, moves, exports and deletes', () async {
      final blobs = MemoryBlobStore();
      final secrets = MemorySecretStore();
      var n = 0;
      final repo = EncryptedVaultRepository(
        blobs: blobs,
        crypto: VaultCrypto(secrets),
        newId: () => 'id${++n}',
      );
      final v1 = (await repo.saveResume(resume, folder: 'Design')).unwrap();
      final v2 = (await repo.saveResume(resume, folder: 'Design')).unwrap();
      expect(v1.version, 1);
      expect(v2.version, 2);
      for (final b in blobs.blobs.values) {
        expect(utf8.decode(b, allowMalformed: true), isNot(contains('Northwind')));
      }
      expect((await repo.openItem('id1')).unwrap().title, resume.title);
      await repo.moveItem('id1', 'Archive');
      final items = (await repo.listItems()).unwrap();
      expect(items.firstWhere((i) => i.id == 'id1').folder, 'Archive');
      expect((await repo.exportItem('id2')).unwrap(), startsWith('memory://'));
      await repo.deleteItem('id2');
      expect((await repo.listItems()).unwrap(), hasLength(1));
      await repo.deleteAll();
      expect(blobs.blobs, isEmpty);
      expect(secrets.values, isEmpty);
    });
  });

  test('vault PIN is stored only as a salted hash', () async {
    final secrets = MemorySecretStore();
    final pin = VaultPin(secrets);
    expect(await pin.isSet, isFalse);
    await pin.set('2468');
    expect(secrets.values.values.any((v) => v.contains('2468')), isFalse);
    expect(await pin.verify('2468'), isTrue);
    expect(await pin.verify('1111'), isFalse);
  });

  group('permission flow', () {
    Future<(FakePermissions, bool?)> run(
      WidgetTester tester,
      FakePermissions perms, {
      bool tapContinue = true,
    }) async {
      bool? result;
      await pumpScreen(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  result = await ensurePermission(context, ref, AppPermission.camera),
              child: const Text('go'),
            ),
          ),
        ),
        overrides: [permissionServiceProvider.overrideWithValue(perms)],
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      if (tapContinue) {
        await tester.ensureVisible(find.byKey(const Key('permission_primary')));
        await tester.tap(find.byKey(const Key('permission_primary')));
        await tester.pumpAndSettle();
      }
      return (perms, result);
    }

    testWidgets('explains first, then asks', (tester) async {
      final (p, r) = await run(
        tester,
        FakePermissions(PermissionStatus.denied, PermissionStatus.granted),
      );
      expect(p.requests, 1);
      expect(r, isTrue);
    });

    testWidgets('blocked permission offers settings and returns false', (tester) async {
      final (p, r) = await run(
        tester,
        FakePermissions(PermissionStatus.permanentlyDenied, PermissionStatus.permanentlyDenied),
      );
      expect(p.requests, 0);
      expect(p.settingsOpened, 1);
      expect(r, isFalse);
    });
  });

  group('vault screen', () {
    Future<void> pumpVault(WidgetTester tester, FakeBiometrics bio) async {
      await pumpScreen(
        tester,
        const VaultScreen(),
        overrides: [
          secretStoreProvider.overrideWithValue(MemorySecretStore()),
          blobStoreProvider.overrideWithValue(MemoryBlobStore()),
          biometricServiceProvider.overrideWithValue(bio),
        ],
      );
      await tester.pumpAndSettle();
    }

    testWidgets('biometric success unlocks, lock button locks again', (tester) async {
      final bio = FakeBiometrics(UnlockCapability.biometrics, UnlockResult.success);
      await pumpVault(tester, bio);
      expect(find.text('Your vault is locked'), findsOneWidget);
      expect(find.text('Unlock with fingerprint or face'), findsOneWidget);
      await tester.tap(find.byKey(const Key('vault_unlock')));
      await tester.pumpAndSettle();
      expect(bio.prompts, 1);
      expect(find.text('Your vault is empty'), findsOneWidget);
      await tester.tap(find.byKey(const Key('vault_lock')));
      await tester.pumpAndSettle();
      expect(find.text('Your vault is locked'), findsOneWidget);
    });

    testWidgets('no secure lock: falls back to creating a vault PIN', (tester) async {
      final bio = FakeBiometrics(UnlockCapability.none, UnlockResult.unavailable);
      await pumpVault(tester, bio);
      expect(find.text('Unlock with vault PIN'), findsOneWidget);
      await tester.tap(find.byKey(const Key('vault_unlock')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('vault_pin')), '1234');
      await tester.enterText(find.byKey(const Key('vault_pin_confirm')), '1234');
      await tester.tap(find.byKey(const Key('vault_pin_ok')));
      await tester.pumpAndSettle();
      expect(bio.prompts, 0);
      expect(find.text('Your vault is empty'), findsOneWidget);
    });
  });
}
