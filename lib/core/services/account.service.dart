import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/auth/auth.service.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/core/sync/sync.service.dart';
import 'package:performance_tracker/core/sync/sync_prefs.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/src/features/Workout/services/advice.service.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';

/// Which screen the app shows; see [AccountService.state].
enum AuthState {
  /// Just signed in to restore an account: checking it on the server and
  /// pulling its data (the first sync).
  checking,

  /// The Google sign-in screen, opened from onboarding to restore an
  /// account that already exists.
  signedOut,

  /// No profile on this device yet: the onboarding form.
  needsProfile,

  /// A profile is on the device: the app. Being signed in to Google is
  /// optional; it is only needed to sync.
  signedIn,
}

/// The device's profile, optional Google sign-in (Auth0) and the resulting
/// [state].
///
/// The app works without signing in: onboarding saves the profile on the
/// device ([completeProfile]) and everything is stored locally. Signing in is
/// only needed to sync ([SyncService]), and is asked for then; it can also be
/// done from the Profile page ([signIn]). A user who already has an account
/// can restore it from onboarding: [showSignIn], [loginWithGoogle], then
/// [restoreSession] registers-or-pulls it with a first sync.
class AccountService {
  final _api = locator<ApiClient>();
  final _auth = locator<AuthService>();
  final _userRepo = locator<UserRepository>();
  final _userService = locator<UserService>();
  final _goalService = locator<UserGoalsService>();

  /// The app shell shows the screen for this state.
  final ValueNotifier<AuthState> state = ValueNotifier(AuthState.needsProfile);

  /// Name and email from the Google account, to prefill onboarding.
  ProfileHint? get profileHint => _auth.profileHint;

  /// Picks the first screen from what is on the device; nothing waits on the
  /// network. Call once at startup.
  void start() {
    state.value = _userRepo.hasUser ? AuthState.signedIn : AuthState.needsProfile;
  }

  /// Whether the user is signed in (has a usable Google session).
  Future<bool> isSignedIn() => _auth.restore();

  /// Opens the Google sign-in without leaving the current screen (e.g. from
  /// the Profile page). Throws `WebAuthenticationException` if it fails or
  /// is cancelled.
  Future<void> signIn() => _auth.login();

  /// From onboarding: shows the sign-in screen to restore an account.
  void showSignIn() => state.value = AuthState.signedOut;

  /// From the sign-in screen: back to onboarding without signing in.
  void backToOnboarding() => state.value = AuthState.needsProfile;

  /// Opens the Google login, then restores the account ([restoreSession]
  /// runs for [AuthState.checking]). Throws `WebAuthenticationException` if
  /// the login fails or is cancelled.
  Future<void> loginWithGoogle() async {
    await _auth.login();
    state.value = AuthState.checking;
  }

  /// After signing in to restore: an account the server knows is pulled to
  /// the device with a first sync and the app opens; an unknown login goes to
  /// onboarding (prefilled from the Google account). Throws if the server
  /// can't be reached, so the caller can offer a retry.
  Future<void> restoreSession() async {
    try {
      await _api.get('/user/me', timeout: const Duration(minutes: 3));
    } on ApiException catch (e) {
      if (!e.isNotRegistered) rethrow;
      state.value = AuthState.needsProfile;
      return;
    }
    await locator<SyncService>().sync();
    state.value = _userRepo.hasUser ? AuthState.signedIn : AuthState.needsProfile;
  }

  /// Gives up restoring: signs out of Google and goes back to onboarding.
  Future<void> cancelRestore() async {
    await _auth.signOut();
    state.value = AuthState.needsProfile;
  }

  /// Saves the user's profile on the device with their first physical
  /// profile and recommended goals, and opens the app. Nothing is sent to
  /// the server until the first sync.
  Future<void> completeProfile({
    required String name,
    required String email,
    required Gender gender,
    required DateTime dateOfBirth,
    required double height,
    required double weight,
    required ActivityLevel activityLevel,
  }) async {
    await _userRepo.registerMe(name: name, email: email, gender: gender, dateOfBirth: dateOfBirth);
    await _userRepo.addProfile(height: height, weight: weight, activityLevel: activityLevel);
    await _userService.getUserData(refresh: true);
    await _goalService.resetGoals();
    state.value = AuthState.signedIn;
  }

  /// Signs out and removes the account's data from the device (call
  /// [SyncService.sync] first to keep unsynced changes). Journal and AI data
  /// (chats, reports, keys) stay. Goes back to onboarding.
  Future<void> signOut() async {
    await _auth.signOut();
    await clearSyncBoxes();
    await locator<SyncPrefs>().clear();
    _clearCaches();
    state.value = AuthState.needsProfile;
  }

  /// Wires the API client to auth: auth headers on every call. A rejected
  /// session only drops the Google sign-in; the data on the device stays
  /// and the app keeps working.
  void connectApiToAuth() {
    _api.headersProvider = _auth.authHeaders;
    _api.onUnauthorized = () => _auth.signOut().ignore();
    _api.onNotRegistered = null;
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
