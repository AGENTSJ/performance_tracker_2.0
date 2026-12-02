import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/user.model.dart';

/// The user account (`/user`) and physical profile history
/// (`/user-physical-profile`).
class UserRepository {
  final _api = locator<ApiClient>();

  /// Registers the signed-in Auth0 login as a user (`POST /user/me`). The
  /// backend takes the auth ID from the token. Returns the new user's payload.
  Future<Map<String, dynamic>> registerMe({
    required String name,
    required String email,
    required Gender gender,
    required DateTime dateOfBirth,
  }) async {
    final data = await _api.post('/user/me', {
      'name': name.trim(),
      'email': email.trim(),
      'gender': gender.name,
      'dateOfBirth': apiDate(dateOfBirth),
    });
    return data as Map<String, dynamic>;
  }

  /// The signed-in user's account.
  Future<Map<String, dynamic>> getMe() async {
    return await _api.get('/user/me') as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateMe({
    required String name,
    required Gender gender,
    required DateTime dateOfBirth,
  }) async {
    final data = await _api.put('/user/me', {
      'name': name.trim(),
      'gender': gender.name,
      'dateOfBirth': apiDate(dateOfBirth),
    });
    return data as Map<String, dynamic>;
  }

  /// The current physical profile, or null if the user has none.
  Future<PhysicalProfile?> getActiveProfile() async {
    final data = await _api.get('/user-physical-profile/physical-profiles/active');
    return data == null
        ? null
        : PhysicalProfile.fromApi(data as Map<String, dynamic>);
  }

  /// The profile in effect on [date], or null.
  Future<PhysicalProfile?> getProfileOn(DateTime date) async {
    final data = await _api.get(
      '/user-physical-profile/physical-profiles/on/${apiDate(date)}',
    );
    return data == null
        ? null
        : PhysicalProfile.fromApi(data as Map<String, dynamic>);
  }

  /// Profile history, newest first.
  Future<List<PhysicalProfile>> listProfiles() async {
    final data = await _api.get('/user-physical-profile/physical-profiles');
    return asJsonList(data).map(PhysicalProfile.fromApi).toList();
  }

  /// Records a new profile, which becomes the active one.
  Future<PhysicalProfile> addProfile({
    required double height,
    required double weight,
    required ActivityLevel activityLevel,
  }) async {
    final data = await _api.post('/user-physical-profile/physical-profiles', {
      'height': height,
      'weight': weight,
      'activityLevel': activityLevel.name,
    });
    return PhysicalProfile.fromApi(data as Map<String, dynamic>);
  }
}
