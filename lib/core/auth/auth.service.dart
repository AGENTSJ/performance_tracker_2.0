import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Who is signed in, as far as the API is concerned.
///
/// The rest of the app only uses this interface: [ApiClient] asks it for
/// [authHeaders], and the app shell listens to [signedIn] to choose between
/// onboarding and the main app.
///
/// Today the only implementation is [DevAuthService] (the backend trusts an
/// `X-User-ID` header). To move to Auth0, add an `Auth0AuthService` that logs
/// in with auth0_flutter and returns `Authorization: Bearer <accessToken>`
/// from [authHeaders], register it in DI instead, and switch the backend's
/// `user.Authenticate` middleware to JWT verification.
abstract class AuthService {
  /// True while a user is signed in.
  final ValueNotifier<bool> signedIn = ValueNotifier(false);

  /// Restores a saved session. Call once at startup.
  Future<void> init();

  /// Headers that identify the caller on every API request.
  Future<Map<String, String>> authHeaders();

  Future<void> signOut();
}

/// Temporary auth for development: the backend user id is stored on the
/// device and sent as `X-User-ID`. There is no password: anyone who knows an
/// id can use it, so this must be replaced (Auth0) before release.
class DevAuthService extends AuthService {
  static const _userIdKey = 'devAuthUserId';

  int? _userId;
  int? get userId => _userId;

  @override
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _userId = prefs.getInt(_userIdKey);
    signedIn.value = _userId != null;
  }

  @override
  Future<Map<String, String>> authHeaders() async =>
      _userId == null ? const {} : {'X-User-ID': '$_userId'};

  /// Signs in as backend user [id]. The caller checks the id is valid.
  Future<void> signInAs(int id) async {
    _userId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_userIdKey, id);
    signedIn.value = true;
  }

  /// Uses [id] for requests without marking the session signed in, so a
  /// registration can finish its setup calls before the app opens.
  void useUserIdForSetup(int id) => _userId = id;

  @override
  Future<void> signOut() async {
    _userId = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userIdKey);
    signedIn.value = false;
  }

  /// A unique stand-in for the auth provider's user id (Auth0's `sub`).
  String newAuthId() {
    final random = Random.secure();
    final suffix = List.generate(
      16,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    return 'dev|$suffix';
  }
}
