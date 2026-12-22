import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/router.dart';
import '../../../../shared/domain/entities/user_profile.dart';
import '../../../auth/data/account_providers.dart';
import '../../data/push_messaging.dart';
import '../../data/push_providers.dart';

class PushState {
  const PushState({this.permitted, this.registered = false, this.banner});

  /// Null until the user has answered the permission question.
  final bool? permitted;

  /// True when this device's token is saved on the user's profile.
  final bool registered;

  /// A message that arrived while the app was open, shown as a banner.
  final PushMessage? banner;

  PushState copyWith({
    bool? permitted,
    bool? registered,
    PushMessage? banner,
    bool clear = false,
  }) => PushState(
    permitted: permitted ?? this.permitted,
    registered: registered ?? this.registered,
    banner: clear ? null : (banner ?? this.banner),
  );
}

/// ViewModel of push notifications for the signed-in user: asks permission,
/// saves the device token in `users/{uid}.fcmTokens`, shows foreground
/// messages as a banner and opens the chat or application of a tapped
/// notification.
class PushViewModel extends Notifier<PushState> {
  final _subs = <StreamSubscription<Object?>>[];
  String? _token;
  String? _uid;

  @override
  PushState build() {
    ref.onDispose(_cancel);
    // Listen (not watch): this ViewModel sits above every screen, and a user
    // change can be noticed while a screen is building. Reacting a moment
    // later keeps Flutter from rebuilding the whole app in the middle of it.
    ref.listen(currentUserIdProvider, (_, uid) => Future.microtask(() => _userChanged(uid)));
    _uid = ref.read(currentUserIdProvider);
    if (_uid != null) Future.microtask(() => _start(_uid!));
    return const PushState();
  }

  void _userChanged(String? uid) {
    if (!ref.mounted || uid == _uid) return;
    _cancel();
    _uid = uid;
    _token = null;
    state = const PushState();
    if (uid != null) _start(uid);
  }

  PushMessaging get _messaging => ref.read(pushMessagingProvider);

  void _cancel() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
  }

  Future<void> _start(String uid) async {
    try {
      final permitted = await _messaging.requestPermission();
      if (!ref.mounted) return;
      state = state.copyWith(permitted: permitted);
      _token = await _messaging.token();
      if (!ref.mounted) return;
      // Debug builds print the token for a Firebase console test message.
      if (kDebugMode && _token != null) debugPrint('FCM device token: $_token');
      if (_token != null) {
        await ref.read(pushTokenStoreProvider).add(uid, _token!);
        if (!ref.mounted) return;
        state = state.copyWith(registered: true);
      }
      _subs
        ..add(
          _messaging.onTokenRefresh.listen((t) {
            _token = t;
            ref.read(pushTokenStoreProvider).add(uid, t).ignore();
          }),
        )
        ..add(_messaging.onForeground.listen((m) => state = state.copyWith(banner: m)))
        ..add(_messaging.onOpened.listen(open));
      final initial = await _messaging.initialMessage();
      if (initial != null && ref.mounted) open(initial);
    } catch (e) {
      // Push is optional: the app works without it.
      debugPrint('Push setup failed: $e');
    }
  }

  /// Opens the chat or application the message is about.
  void open(PushMessage m) {
    if (!ref.mounted) return;
    state = state.copyWith(clear: true);
    final route = pushRoute(m, ref.read(currentRoleProvider) ?? UserRole.seeker);
    if (route != null) ref.read(routerProvider).go(route);
  }

  void dismissBanner() => state = state.copyWith(clear: true);

  /// Called before signing out: this device should no longer receive the
  /// user's notifications.
  Future<void> forgetDevice() async {
    final uid = _uid;
    final token = _token;
    if (uid == null || token == null) return;
    try {
      await ref.read(pushTokenStoreProvider).remove(uid, token);
    } catch (e) {
      debugPrint('Could not remove the push token: $e');
    }
  }
}

final pushViewModelProvider = NotifierProvider<PushViewModel, PushState>(PushViewModel.new);
