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

/// Registration, sign-in and sign-out.
///
/// Uses [DevAuthService] for now. With Auth0, [register] becomes: log in
/// with Auth0, then create the backend user with the token's `sub` as
/// authId (or find it), then save the physical profile.
class AccountService {
  final _api = locator<ApiClient>();
  final _auth = locator<DevAuthService>();
  final _userRepo = locator<UserRepository>();
  final _userService = locator<UserService>();
  final _goalService = locator<UserGoalsService>();

  /// Creates the user, their first physical profile and recommended goals,
  /// then signs in.
  Future<User> register({
    required String name,
    required String email,
    required Gender gender,
    required DateTime dateOfBirth,
    required double height,
    required double weight,
    required ActivityLevel activityLevel,
  }) async {
    final created = await _userRepo.createUser(
      name: name,
      email: email,
      authId: _auth.newAuthId(),
      gender: gender,
      dateOfBirth: dateOfBirth,
    );
    final id = created['id'] as int;
    // Authenticate the setup calls before the app opens. The account exists
    // from here on, so a failing setup step doesn't undo the sign-in (the
    // email couldn't be registered again): the profile can be edited later
    // and goals are created on first use.
    _auth.useUserIdForSetup(id);
    try {
      await _userRepo.addProfile(
        height: height,
        weight: weight,
        activityLevel: activityLevel,
      );
      await _userService.getUserData(refresh: true);
      await _goalService.resetGoals();
    } catch (_) {
      // Signed in below regardless; see above.
    }
    await _auth.signInAs(id);
    return _userService.getUserData();
  }

  /// Signs in as an existing backend user. Throws if the id is unknown.
  Future<User> signInWithUserId(int id) async {
    _auth.useUserIdForSetup(id);
    try {
      final user = await _userService.getUserData(refresh: true);
      await _auth.signInAs(id);
      return user;
    } catch (_) {
      await _auth.signOut();
      _userService.clearCache();
      rethrow;
    }
  }

  /// Signs out and forgets every cached cloud value. Local data (journal, AI
  /// chats and reports) stays on the device.
  Future<void> signOut() async {
    await _auth.signOut();
    _clearCaches();
  }

  /// Wires the API client to the auth service: auth headers on every call,
  /// and sign-out when the server rejects the user.
  void connectApiToAuth() {
    _api.headersProvider = _auth.authHeaders;
    _api.onUnauthorized = () {
      if (_auth.signedIn.value) signOut();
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
