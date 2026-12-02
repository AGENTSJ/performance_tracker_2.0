import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';

/// Goal history: `/journey-and-goals/goals`.
class UserGoalRepository {
  final _api = locator<ApiClient>();

  /// The active goal, or null if the user has none yet.
  Future<UserGoal?> getActiveGoal() async {
    final data = await _api.get('/journey-and-goals/goals/active');
    return data == null ? null : UserGoal.fromApi(data as Map<String, dynamic>);
  }

  /// Every goal, newest first.
  Future<List<UserGoal>> getAllGoals() async {
    final data = await _api.get('/journey-and-goals/goals');
    return asJsonList(data).map(UserGoal.fromApi).toList();
  }

  /// Saves a new goal as the active one. Fails with a conflict while a
  /// journey is ongoing.
  Future<UserGoal> addGoal({
    required int stepGoal,
    required double targetWeight,
    required double caloricChangeGoal,
  }) async {
    final data = await _api.post('/journey-and-goals/goals', {
      'calorieChangeGoal': caloricChangeGoal,
      'stepGoal': stepGoal,
      'targetWeight': targetWeight,
    });
    return UserGoal.fromApi(data as Map<String, dynamic>);
  }
}
