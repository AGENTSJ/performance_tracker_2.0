import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';

/// The signed-in user: account details plus active physical profile.
///
/// The user is cached after the first load; [userNotifier] fires whenever it
/// changes so screens showing the user can refresh.
class UserService {
  final _userRepo = locator<UserRepository>();

  User? _cached;
  Future<User>? _loading;
  final ValueNotifier<User?> userNotifier = ValueNotifier(null);

  /// The signed-in user. Loaded from the API once, then served from cache
  /// unless [refresh] is set.
  Future<User> getUserData({bool refresh = false}) {
    if (!refresh && _cached != null) return Future.value(_cached!);
    if (!refresh && _loading != null) return _loading!;
    final loading = _load();
    _loading = loading;
    return loading.whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
  }

  Future<User> _load() async {
    final results = await Future.wait([
      _userRepo.getMe(),
      _userRepo.getActiveProfile(),
    ]);
    final user = User.fromApi(
      results[0] as Map<String, dynamic>,
      results[1] as PhysicalProfile?,
    );
    _set(user);
    return user;
  }

  /// The cached user, if loaded. Prefer [getUserData].
  User? get cachedUser => _cached;

  /// Saves [user]'s details. Account fields (name, gender, date of birth) and
  /// the physical profile (height, weight, activity level) are saved only if
  /// they changed; a profile change adds a new profile to the history.
  Future<User> updateUser(User user) async {
    final before = _cached ?? await getUserData();
    final accountChanged =
        user.name != before.name ||
        user.gender != before.gender ||
        user.dateOfBirth != before.dateOfBirth;
    final profileChanged =
        user.height != before.height ||
        user.weight != before.weight ||
        user.activityLevel != before.activityLevel;

    if (accountChanged && user.dateOfBirth != null) {
      await _userRepo.updateMe(
        name: user.name,
        gender: user.gender,
        dateOfBirth: user.dateOfBirth!,
      );
    }
    if (profileChanged) {
      await _userRepo.addProfile(
        height: user.height,
        weight: user.weight,
        activityLevel: user.activityLevel ?? ActivityLevel.sedentary,
      );
    }
    return getUserData(refresh: true);
  }

  /// The physical profile in effect on [date] (null if none then).
  Future<PhysicalProfile?> getProfileOn(DateTime date) =>
      _userRepo.getProfileOn(date);

  /// Forgets the cached user (on sign-out).
  void clearCache() {
    _cached = null;
    _loading = null;
    userNotifier.value = null;
  }

  void _set(User user) {
    _cached = user;
    userNotifier.value = user;
  }
}
