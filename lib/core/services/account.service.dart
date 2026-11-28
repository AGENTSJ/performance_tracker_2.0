import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/auth/auth.service.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/src/features/Workout/services/advice.service.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';

/// Which screen the app shows; see [AccountService.state].
enum AuthState {
  /// Startup, or just logged in: asking the backend whether this login is
  /// registered.
  checking,

  /// No session: the login screen.
  signedOut,

  /// Logged in, but no backend user yet: the profile completion form.
  needsProfile,

  /// Logged in and registered: the app.
  signedIn,
}

/// Login, registration and sign-out, and the resulting [state].
///
/// [loginWithGoogle] logs in with Auth0, then `GET /user/me` decides between
/// [AuthState.signedIn] and [AuthState.needsProfile] (403
/// USER_NOT_REGISTERED); [completeProfile] registers with `POST /user/me`.
class AccountService {
  final _api = locator<ApiClient>();
  final _auth = locator<AuthService>();
  final _userRepo = locator<UserRepository>();
  final _userService = locator<UserService>();
  final _goalService = locator<UserGoalsService>();

  /// The app shell shows the screen for this state.
  final ValueNotifier<AuthState> state = ValueNotifier(AuthState.checking);

  /// Name and email from the Google account, to prefill profile completion.
  ProfileHint? get profileHint => _auth.profileHint;

  /// Decides the screen for [AuthState.checking]: login if there's no saved
  /// session, otherwise asks the backend whether the user is registered.
  /// Throws if the backend can't be reached; the session is kept, so the
  /// caller can offer a retry.
  Future<void> restoreSession() async {
    if (!await _auth.restore()) {
      state.value = AuthState.signedOut;
      return;
    }
    try {
      await _userService.getUserData(refresh: true);
      state.value = AuthState.signedIn;
    } on ApiException catch (e) {
      if (e.isNotRegistered) {
        state.value = AuthState.needsProfile;
        return;
      }
      // A 401 has already signed out (see connectApiToAuth).
      if (e.isUnauthorized) return;
      rethrow;
    }
  }

  /// Opens the Google login, then checks registration (the shell runs
  /// [restoreSession] for [AuthState.checking]). Throws
  /// `WebAuthenticationException` if the login fails or is cancelled.
  Future<void> loginWithGoogle() async {
    await _auth.login();
    state.value = AuthState.checking;
  }

  /// Registers the user, then saves their first physical profile and
  /// recommended goals, and opens the app.
  Future<void> completeProfile({
    required String name,
    required String email,
    required Gender gender,
    required DateTime dateOfBirth,
    required double height,
    required double weight,
    required ActivityLevel activityLevel,
  }) async {
    await _registerMe(name, email, gender, dateOfBirth);

    // The account exists from here on, so a failing setup step doesn't stop
    // the app from opening: the profile can be edited later and goals are
    // created on first use.
    try {
      await _userRepo.addProfile(
        height: height,
        weight: weight,
        activityLevel: activityLevel,
      );
      await _userService.getUserData(refresh: true);
      await _goalService.resetGoals();
    } catch (_) {
      // See above.
    }
    state.value = AuthState.signedIn;
  }

  Future<void> _registerMe(
    String name,
    String email,
    Gender gender,
    DateTime dateOfBirth,
  ) async {
    try {
      await _userRepo.registerMe(
        name: name,
        email: email,
        gender: gender,
        dateOfBirth: dateOfBirth,
      );
    } on ApiException catch (e) {
      if (!e.isConflict) rethrow;
      // Either this login registered already (e.g. a retry after a timeout),
      // which is fine, or the email belongs to another account.
      try {
        await _userService.getUserData(refresh: true);
      } on ApiException {
        throw ApiException(
          status: 409,
          code: 'CONFLICT',
          message: 'That email is already used by another account',
        );
      }
    }
  }

  /// Signs out and forgets every cached cloud value. Local data (journal, AI
  /// chats and reports) stays on the device.
  Future<void> signOut() async {
    await _auth.signOut();
    _clearCaches();
    state.value = AuthState.signedOut;
  }

  /// Wires the API client to auth: auth headers on every call, sign-out when
  /// the session is rejected, and profile completion when the backend has no
  /// user for this login.
  void connectApiToAuth() {
    _api.headersProvider = _auth.authHeaders;
    _api.onUnauthorized = () {
      if (state.value != AuthState.signedOut) signOut();
    };
    _api.onNotRegistered = () {
      if (state.value == AuthState.signedIn) {
        _clearCaches();
        state.value = AuthState.needsProfile;
      }
    };
  }

  void _clearCaches() {
    _userService.clearCache();
    _goalService.invalidate();
    locator<WorkoutService>().invalidate();
    locator<RoutineService>().invalidate();
    locator<AdviceService>().invalidate();
    locator<JourneyService>().invalidate();
  }
}
