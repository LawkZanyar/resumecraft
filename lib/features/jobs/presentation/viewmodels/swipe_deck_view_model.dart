import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/jobs_providers.dart';
import '../../data/motion_sensors.dart';
import '../../domain/motion_gestures.dart';

/// What a swipe did with a job card.
enum SwipeAction { save, skip, open }

/// One swipe, kept so it can be undone.
class SwipeRecord {
  const SwipeRecord(this.job, this.action);

  final Job job;
  final SwipeAction action;
}

/// Whether "Tilt to swipe" can be used on this device.
enum TiltSupport { unknown, available, unavailable }

/// Something the deck did by itself (tilt or shake), for the View to give
/// haptic feedback and a short message. [id] grows with every event.
class DeckEvent {
  const DeckEvent(this.id, this.message);

  final int id;
  final String message;
}

class SwipeDeckState {
  const SwipeDeckState({
    this.cards = const [],
    this.history = const [],
    this.loading = true,
    this.error,
    this.tiltMode = false,
    this.tiltSupport = TiltSupport.unknown,
    this.tiltProgress = 0,
    this.event,
  });

  /// Jobs still to swipe; the first one is on top.
  final List<Job> cards;

  /// Swipes that can be undone, newest last.
  final List<SwipeRecord> history;
  final bool loading;
  final String? error;
  final bool tiltMode;
  final TiltSupport tiltSupport;

  /// -1 (tilted left) to 1 (tilted right), for the tilt indicator.
  final double tiltProgress;
  final DeckEvent? event;

  Job? get top => cards.isEmpty ? null : cards.first;
  bool get canUndo => history.isNotEmpty;

  SwipeDeckState copyWith({
    List<Job>? cards,
    List<SwipeRecord>? history,
    bool? loading,
    String? error,
    bool? tiltMode,
    TiltSupport? tiltSupport,
    double? tiltProgress,
    DeckEvent? event,
  }) => SwipeDeckState(
    cards: cards ?? this.cards,
    history: history ?? this.history,
    loading: loading ?? this.loading,
    error: error,
    tiltMode: tiltMode ?? this.tiltMode,
    tiltSupport: tiltSupport ?? this.tiltSupport,
    tiltProgress: tiltProgress ?? this.tiltProgress,
    event: event ?? this.event,
  );
}

/// ViewModel of the job swipe deck: right saves a job, left skips it, up
/// opens it. "Tilt to swipe" uses the gyroscope (tilt right to save, left to
/// skip); shaking the phone undoes the last swipe.
class SwipeDeckViewModel extends Notifier<SwipeDeckState> {
  static const maxHistory = 20;

  final _tilt = TiltDetector();
  final _shake = ShakeDetector();
  StreamSubscription<MotionSample>? _gyroSub;
  StreamSubscription<MotionSample>? _shakeSub;
  int _events = 0;

  String? _uid;

  @override
  SwipeDeckState build() {
    // A different user gets a fresh deck.
    _uid = ref.watch(currentUserIdProvider);
    ref.onDispose(() {
      _gyroSub?.cancel();
      _shakeSub?.cancel();
    });
    _listenForShake();
    Future.microtask(load);
    return const SwipeDeckState();
  }

  /// Loads jobs the user has not saved yet: sample or live listings plus open
  /// posts made in the app.
  Future<void> load() async {
    state = state.copyWith(loading: true);
    final repo = ref.read(jobRepositoryProvider);
    final uid = _uid;
    final found = await repo.searchJobs(const JobQuery(pageSize: 30));
    Future<List<Job>> firstOf(Stream<List<Job>> s) async {
      try {
        return await s.first.timeout(const Duration(seconds: 5));
      } catch (_) {
        return const []; // optional extras: the listings are enough to swipe
      }
    }

    final posts = await firstOf(ref.read(jobPostRepositoryProvider).watchOpenPosts());
    final savedJobs = uid == null ? const <Job>[] : await firstOf(repo.watchSavedJobs(uid));
    if (!ref.mounted) return;
    final page = found.valueOrNull;
    if (page == null && posts.isEmpty) {
      state = state.copyWith(loading: false, error: found.failureOrNull?.message);
      return;
    }
    final saved = {for (final j in savedJobs) j.jobId};
    final seen = <String>{};
    final cards = [
      for (final j in [...posts, ...?page?.jobs])
        if (!saved.contains(j.jobId) && seen.add(j.jobId)) j,
    ];
    state = state.copyWith(loading: false, cards: cards, history: const []);
  }

  /// Applies [action] to the top card. Returns what was done, or null when the
  /// deck is empty. "Open" removes the card too; the View opens the job.
  Future<SwipeRecord?> swipe(SwipeAction action) async {
    final job = state.top;
    if (job == null) return null;
    final record = SwipeRecord(job, action);
    final history = [...state.history, record];
    state = state.copyWith(
      cards: state.cards.sublist(1),
      history: history.length > maxHistory ? history.sublist(1) : history,
    );
    if (action == SwipeAction.save) {
      final uid = _uid;
      if (uid != null) await ref.read(jobRepositoryProvider).saveJob(uid, job);
    }
    return record;
  }

  /// Puts the last swiped card back on top (and un-saves it if it was saved).
  Future<SwipeRecord?> undo() async {
    if (state.history.isEmpty) return null;
    final last = state.history.last;
    state = state.copyWith(
      cards: [last.job, ...state.cards],
      history: state.history.sublist(0, state.history.length - 1),
    );
    if (last.action == SwipeAction.save) {
      final uid = _uid;
      if (uid != null) await ref.read(jobRepositoryProvider).removeSavedJob(uid, last.job.jobId);
    }
    return last;
  }

  /// Turns "Tilt to swipe" on or off. Checks for a gyroscope the first time;
  /// without one the mode stays off and the View explains why.
  Future<void> setTiltMode(bool on) async {
    if (!on) {
      await _gyroSub?.cancel();
      _gyroSub = null;
      state = state.copyWith(tiltMode: false, tiltProgress: 0);
      return;
    }
    final sensors = ref.read(motionSensorsProvider);
    if (state.tiltSupport == TiltSupport.unknown) {
      final has = await sensors.hasGyroscope();
      if (!ref.mounted) return;
      state = state.copyWith(tiltSupport: has ? TiltSupport.available : TiltSupport.unavailable);
    }
    if (state.tiltSupport != TiltSupport.available) return;
    _tilt.reset();
    await _gyroSub?.cancel();
    _gyroSub = sensors.gyroscope().listen(_onGyro, onError: (_) => setTiltMode(false));
    state = state.copyWith(tiltMode: true);
  }

  void _onGyro(MotionSample s) {
    final dir = _tilt.add(s.y, s.time);
    if (dir == null) {
      final p = _tilt.progress;
      if ((p - state.tiltProgress).abs() > 0.05) state = state.copyWith(tiltProgress: p);
      return;
    }
    if (state.top == null) return;
    final title = state.top!.title;
    final action = dir == TiltDirection.right ? SwipeAction.save : SwipeAction.skip;
    swipe(action);
    state = state.copyWith(
      tiltProgress: 0,
      event: DeckEvent(++_events, action == SwipeAction.save ? 'Saved "$title"' : 'Skipped'),
    );
  }

  void _listenForShake() {
    try {
      _shakeSub = ref.read(motionSensorsProvider).userAccelerometer().listen(
        (s) async {
          if (!_shake.add(s.x, s.y, s.z, s.time)) return;
          final undone = await undo();
          if (undone != null && ref.mounted) {
            state = state.copyWith(
              event: DeckEvent(++_events, 'Undo: "${undone.job.title}" is back'),
            );
          }
        },
        onError: (_) {}, // no accelerometer: the Undo button still works
      );
    } catch (_) {
      // Sensors are not available on this platform.
    }
  }
}

final swipeDeckViewModelProvider = NotifierProvider.autoDispose<SwipeDeckViewModel, SwipeDeckState>(
  SwipeDeckViewModel.new,
);
