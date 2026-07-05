import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase/client.dart';

/// Registers the current device's FCM token in the `fcm_tokens` table,
/// keeps it up-to-date on refresh, and deletes it on sign-out.
///
/// Call `ref.read(fcmRegistrarProvider).ensureRegistered()` after login.
class FcmRegistrar {
  FcmRegistrar(this._ref);
  final Ref _ref;
  StreamSubscription<String>? _tokenRefreshSub;

  Future<void> ensureRegistered() async {
    final sb = _ref.read(supabaseProvider);
    final uid = sb.auth.currentUser?.id;
    if (uid == null) return;

    final settings = await FirebaseMessaging.instance.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await _upsert(uid, token);
    }
    _tokenRefreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((t) {
      _upsert(uid, t);
    });
  }

  Future<void> _upsert(String uid, String token) async {
    final sb = _ref.read(supabaseProvider);
    await sb.from('fcm_tokens').upsert({
      'user_id': uid,
      'token': token,
      'platform': _platform(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> unregister() async {
    final sb = _ref.read(supabaseProvider);
    final uid = sb.auth.currentUser?.id;
    final token = await FirebaseMessaging.instance.getToken();
    if (uid == null || token == null) return;
    await sb.from('fcm_tokens').delete().eq('user_id', uid).eq('token', token);
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
  }

  String _platform() {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'other';
  }
}

final fcmRegistrarProvider = Provider<FcmRegistrar>((ref) => FcmRegistrar(ref));

/// Watches auth state; automatically registers/unregisters on session change.
final fcmLifecycleProvider = Provider<void>((ref) {
  ref.listen(authStateProvider, (_, next) {
    final session = next.value?.session;
    if (session != null) {
      ref.read(fcmRegistrarProvider).ensureRegistered();
    } else {
      ref.read(fcmRegistrarProvider).unregister();
    }
  });
});
