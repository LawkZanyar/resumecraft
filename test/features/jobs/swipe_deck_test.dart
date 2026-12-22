import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resumecraft/app/theme/app_theme.dart';
import 'package:resumecraft/features/auth/data/account_providers.dart';
import 'package:resumecraft/features/jobs/data/jobs_providers.dart';
import 'package:resumecraft/features/jobs/data/motion_sensors.dart';
import 'package:resumecraft/features/jobs/domain/motion_gestures.dart';
import 'package:resumecraft/features/jobs/presentation/viewmodels/swipe_deck_view_model.dart';
import 'package:resumecraft/features/jobs/presentation/views/job_deck_screen.dart';
import 'package:resumecraft/shared/data/fakes/fake_auth_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_post_repository.dart';
import 'package:resumecraft/shared/data/fakes/fake_job_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';

import '../../helpers/test_app.dart';

/// Motion sensors driven by the test.
class FakeMotion implements MotionSensors {
  FakeMotion({this.gyro = true});

  final bool gyro;
  final gyroEvents = StreamController<MotionSample>.broadcast();
  final accelEvents = StreamController<MotionSample>.broadcast();

  @override
  Stream<MotionSample> gyroscope() => gyroEvents.stream;

  @override
  Stream<MotionSample> userAccelerometer() => accelEvents.stream;

  @override
  Future<bool> hasGyroscope() async => gyro;

  /// Rotates the phone at [speed] rad/s for [ms] milliseconds (50 readings/s).
  void rotate(double speed, {int ms = 400, DateTime? from}) {
    final t0 = from ?? DateTime(2026);
    for (var t = 0; t <= ms; t += 20) {
      gyroEvents.add(MotionSample(0, speed, 0, t0.add(Duration(milliseconds: t))));
    }
  }

  /// Three strong jolts within half a second.
  void shake() {
    final t0 = DateTime(2026);
    for (final t in [0, 200, 400]) {
      accelEvents.add(MotionSample(20, 0, 0, t0.add(Duration(milliseconds: t))));
    }
  }
}

Future<(ProviderContainer, FakeJobRepository, FakeMotion)> deck({bool gyro = true}) async {
  final jobs = FakeJobRepository(latency: Duration.zero);
  final motion = FakeMotion(gyro: gyro);
  final base = await baseOverrides();
  final c = ProviderContainer(
    overrides: [
      ...base,
      jobRepositoryProvider.overrideWithValue(jobs),
      jobPostRepositoryProvider.overrideWithValue(FakeJobPostRepository()),
      motionSensorsProvider.overrideWithValue(motion),
    ],
  );
  addTearDown(c.dispose);
  await c
      .read(authRepositoryProvider)
      .signIn(email: FakeAuthRepository.sampleEmail, password: FakeAuthRepository.samplePassword);
  c.listen(currentUserIdProvider, (_, _) {});
  while (c.read(currentUserIdProvider) == null) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  c.listen(swipeDeckViewModelProvider, (_, _) {});
  while (c.read(swipeDeckViewModelProvider).loading) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return (c, jobs, motion);
}

Future<Set<String>> savedIds(FakeJobRepository jobs) async => {
  for (final j in await jobs.watchSavedJobs(sampleSeekerId).first) j.jobId,
};

void main() {
  group('TiltDetector', () {
    test('a clear tilt to the right gives one "right", then cools down', () {
      final d = TiltDetector();
      final t0 = DateTime(2026);
      final hits = <TiltDirection>[];
      for (var t = 0; t <= 600; t += 20) {
        final r = d.add(3, t0.add(Duration(milliseconds: t)));
        if (r != null) hits.add(r);
      }
      expect(hits, [TiltDirection.right]);
    });

    test('tilting left gives "left"', () {
      final d = TiltDetector();
      final t0 = DateTime(2026);
      TiltDirection? hit;
      for (var t = 0; t <= 400 && hit == null; t += 20) {
        hit = d.add(-3, t0.add(Duration(milliseconds: t)));
      }
      expect(hit, TiltDirection.left);
    });

    test('slow drift never counts as a tilt', () {
      final d = TiltDetector();
      final t0 = DateTime(2026);
      for (var t = 0; t <= 10000; t += 20) {
        expect(d.add(0.3, t0.add(Duration(milliseconds: t))), isNull);
      }
    });
  });

  group('ShakeDetector', () {
    test('three jolts close together are a shake', () {
      final d = ShakeDetector();
      final t0 = DateTime(2026);
      expect(d.add(20, 0, 0, t0), isFalse);
      expect(d.add(0, 20, 0, t0.add(const Duration(milliseconds: 200))), isFalse);
      expect(d.add(0, 0, 20, t0.add(const Duration(milliseconds: 400))), isTrue);
    });

    test('normal movement is not a shake', () {
      final d = ShakeDetector();
      final t0 = DateTime(2026);
      for (var t = 0; t < 2000; t += 20) {
        expect(d.add(3, 2, 1, t0.add(Duration(milliseconds: t))), isFalse);
      }
    });
  });

  group('SwipeDeckViewModel', () {
    test('right saves the job, undo puts it back and un-saves it', () async {
      final (c, jobs, _) = await deck();
      final vm = c.read(swipeDeckViewModelProvider.notifier);
      final first = c.read(swipeDeckViewModelProvider).top!;
      final count = c.read(swipeDeckViewModelProvider).cards.length;
      await vm.swipe(SwipeAction.save);
      expect(await savedIds(jobs), contains(first.jobId));
      expect(c.read(swipeDeckViewModelProvider).cards, hasLength(count - 1));
      await vm.undo();
      expect(c.read(swipeDeckViewModelProvider).top!.jobId, first.jobId);
      expect(await savedIds(jobs), isNot(contains(first.jobId)));
    });

    test('left skips without saving', () async {
      final (c, jobs, _) = await deck();
      await c.read(swipeDeckViewModelProvider.notifier).swipe(SwipeAction.skip);
      expect(await savedIds(jobs), isEmpty);
      expect(c.read(swipeDeckViewModelProvider).history.single.action, SwipeAction.skip);
    });

    test('tilt to swipe: tilting right saves the top job', () async {
      final (c, jobs, motion) = await deck();
      final vm = c.read(swipeDeckViewModelProvider.notifier);
      final first = c.read(swipeDeckViewModelProvider).top!;
      await vm.setTiltMode(true);
      expect(c.read(swipeDeckViewModelProvider).tiltMode, isTrue);
      motion.rotate(3);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await savedIds(jobs), contains(first.jobId));
      expect(c.read(swipeDeckViewModelProvider).event!.message, contains('Saved'));
    });

    test('shaking the phone undoes the last swipe', () async {
      final (c, _, motion) = await deck();
      final vm = c.read(swipeDeckViewModelProvider.notifier);
      final first = c.read(swipeDeckViewModelProvider).top!;
      await vm.swipe(SwipeAction.skip);
      motion.shake();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.read(swipeDeckViewModelProvider).top!.jobId, first.jobId);
      expect(c.read(swipeDeckViewModelProvider).event!.message, contains('Undo'));
    });

    test('without a gyroscope tilt mode stays off', () async {
      final (c, _, _) = await deck(gyro: false);
      await c.read(swipeDeckViewModelProvider.notifier).setTiltMode(true);
      final s = c.read(swipeDeckViewModelProvider);
      expect(s.tiltMode, isFalse);
      expect(s.tiltSupport, TiltSupport.unavailable);
    });
  });

  group('JobDeckScreen', () {
    Future<(ProviderContainer, FakeJobRepository)> pumpDeck(WidgetTester tester) async {
      final jobs = FakeJobRepository(latency: Duration.zero);
      final base = await baseOverrides();
      final c = ProviderContainer(
        overrides: [
          ...base,
          jobRepositoryProvider.overrideWithValue(jobs),
          jobPostRepositoryProvider.overrideWithValue(FakeJobPostRepository()),
          motionSensorsProvider.overrideWithValue(FakeMotion()),
        ],
        retry: (_, _) => null,
      );
      addTearDown(c.dispose);
      await signInSample(c);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(theme: AppTheme.light, home: const JobDeckScreen()),
        ),
      );
      // The deck loads listings and posts with real streams: let both the real
      // and the test clock run until the first card is shown.
      for (var i = 0; i < 100 && c.read(swipeDeckViewModelProvider).top == null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pump();
      return (c, jobs);
    }

    testWidgets('dragging the card to the right saves the job', (tester) async {
      final (c, jobs) = await pumpDeck(tester);
      final first = c.read(swipeDeckViewModelProvider).top!;
      await tester.drag(find.byKey(const Key('deck_top_card')), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(() => savedIds(jobs)), contains(first.jobId));
      expect(find.text('Saved "${first.title}"'), findsOneWidget);
    });

    testWidgets('the Skip and Undo buttons work', (tester) async {
      final (c, _) = await pumpDeck(tester);
      final first = c.read(swipeDeckViewModelProvider).top!;
      await tester.tap(find.byKey(const Key('deck_skip')));
      await tester.pumpAndSettle();
      expect(c.read(swipeDeckViewModelProvider).top!.jobId, isNot(first.jobId));
      await tester.tap(find.byKey(const Key('deck_undo')));
      await tester.pumpAndSettle();
      expect(c.read(swipeDeckViewModelProvider).top!.jobId, first.jobId);
    });

    testWidgets('landscape: the deck and the buttons fit side by side', (tester) async {
      tester.view.physicalSize = const Size(2400, 1080);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpDeck(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('deck_save')), findsOneWidget);
      final card = tester.getRect(find.byKey(const Key('deck_top_card')));
      final save = tester.getRect(find.byKey(const Key('deck_save')));
      expect(save.left, greaterThan(card.right));
    });
  });
}
