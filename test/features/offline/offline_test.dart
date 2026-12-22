import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/theme/app_theme.dart';
import 'package:resumecraft/features/offline/data/connectivity_service.dart';
import 'package:resumecraft/features/offline/presentation/viewmodels/offline_view_model.dart';
import 'package:resumecraft/features/offline/presentation/widgets/offline_banner.dart';
import 'package:resumecraft/features/resume/data/resume_providers.dart';
import 'package:resumecraft/features/resume/presentation/views/resume_list_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_resume_repository.dart';

import '../../helpers/test_app.dart';

/// A network switch for tests.
class FakeNetwork implements ConnectivityService {
  FakeNetwork({this.online = true});

  bool online;
  final _changes = StreamController<bool>.broadcast();

  void set(bool on) {
    online = on;
    _changes.add(on);
  }

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get changes => _changes.stream;
}

void main() {
  group('OfflineViewModel', () {
    test('offline, then syncing until Firestore has sent the changes, then online', () async {
      final net = FakeNetwork();
      final sync = Completer<void>();
      final c = ProviderContainer(
        overrides: [
          connectivityServiceProvider.overrideWithValue(net),
          waitForSyncProvider.overrideWithValue(() => sync.future),
        ],
      );
      addTearDown(c.dispose);
      c.listen(offlineViewModelProvider, (_, _) {});
      expect(c.read(offlineViewModelProvider), NetworkStatus.online);
      net.set(false);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(offlineViewModelProvider), NetworkStatus.offline);
      net.set(true);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(offlineViewModelProvider), NetworkStatus.syncing);
      sync.complete();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(offlineViewModelProvider), NetworkStatus.online);
    });

    test('starting without a connection shows offline at once', () async {
      final c = ProviderContainer(
        overrides: [connectivityServiceProvider.overrideWithValue(FakeNetwork(online: false))],
      );
      addTearDown(c.dispose);
      c.listen(offlineViewModelProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      expect(c.read(offlineViewModelProvider), NetworkStatus.offline);
    });
  });

  testWidgets('the banner appears over the app while offline and goes away after', (
    tester,
  ) async {
    final net = FakeNetwork();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectivityServiceProvider.overrideWithValue(net),
          waitForSyncProvider.overrideWithValue(() async {}),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (_, child) => OfflineBanner(child: child!),
          home: const Scaffold(body: Text('Home')),
        ),
      ),
    );
    expect(find.byKey(const Key('offline_banner')), findsNothing);
    net.set(false);
    await tester.pump();
    expect(find.textContaining("You're offline"), findsOneWidget);
    expect(find.text('Home'), findsOneWidget, reason: 'the app stays usable');
    net.set(true);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('offline_banner')), findsNothing);
  });

  testWidgets('a resume with changes not sent yet says "Waiting to sync"', (tester) async {
    final repo = FakeResumeRepository(latency: Duration.zero);
    final c = await pumpScreen(
      tester,
      const ResumeListScreen(),
      overrides: [
        resumeRepositoryProvider.overrideWithValue(repo),
        pendingResumeIdsProvider.overrideWith(
          (ref) => Stream.value({'sample-resume-designer-sample-user'}),
        ),
      ],
    );
    await signInSample(c);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('resume_pending')), findsOneWidget);
    expect(find.text('Waiting to sync'), findsOneWidget);
  });
}
