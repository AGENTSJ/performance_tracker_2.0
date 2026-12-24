import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';

/// Goal history, kept on the device (synced through `/datasync`). Goals are
/// records of their own box (local key = [UserGoal.id]); the active goal is
/// a pointer in the meta box (`activeGoal`: `{key, _updatedAt}`).
class UserGoalRepository {
  final _meta = SyncBox(SyncCollection.meta);
  final goals = SyncBox(SyncCollection.goals);
  final _journeys = SyncBox(SyncCollection.journeys);

  static const _activeKey = 'activeGoal';

  /// The active goal, or null if the user has none yet.
  Future<UserGoal?> getActiveGoal() async {
    final key = _meta.get(_activeKey)?['key'];
    final r = key == null ? null : goals.get(key);
    return r == null ? null : _goal(key as int, r);
  }

  /// Every goal, newest first.
  Future<List<UserGoal>> getAllGoals() async {
    return [for (final e in goals.entries) _goal(e.key as int, e.value)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Saves a new goal as the active one. Fails with a conflict while a
  /// journey is ongoing.
  Future<UserGoal> addGoal({
    required int stepGoal,
    required double targetWeight,
    required double caloricChangeGoal,
  }) async {
    final ongoing = _journeys.entries.any((e) => e.value['active'] == true && e.value['journeyState'] == 'OnGoing');
    if (ongoing) {
      throw ApiException(code: 'CONFLICT', status: 409, message: 'Stop the ongoing journey before changing your goal');
    }
    final key = await goals.add({
      'calorieChangeGoal': caloricChangeGoal,
      'stepGoal': stepGoal,
      'targetWeight': targetWeight,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
    await _meta.put(_activeKey, {'key': key});
    return _goal(key, goals.get(key)!);
  }

  static UserGoal _goal(int key, Map<String, dynamic> r) => UserGoal.fromApi({...r, 'id': key});

  // -------------------------------------------------------------------------
  // Sync
  // -------------------------------------------------------------------------

  /// Goals made after [since] (they never change once made).
  List<Map<String, dynamic>> pendingRecords(DateTime? since) => [
    for (final e in goals.changedAfter(since))
      {
        'clientId': e.value['clientId'],
        'id': e.value['id'] ?? 0,
        'calorieChangeGoal': e.value['calorieChangeGoal'],
        'stepGoal': e.value['stepGoal'],
        'targetWeight': e.value['targetWeight'],
        'createdAt': e.value['createdAt'],
      },
  ];

  /// The active goal if switched after [since], as a reference.
  Map<String, dynamic>? pendingActiveGoal(DateTime? since) => pendingPointer(_meta, _activeKey, goals, since);

  /// Applies goals and the active goal from sync-down. On the first sync
  /// ([since] null) into an account that already has a goal, the server's
  /// active goal wins and goals only made on this device are dropped, unless
  /// a journey uses them.
  Future<void> applyDown({
    required List<Map<String, dynamic>> records,
    Map<String, dynamic>? activeGoal,
    required DateTime? since,
  }) async {
    await applyDownHistory(goals, records);
    if (activeGoal != null) {
      await applyDownPointer(_meta, _activeKey, goals, activeGoal, since);
      if (since == null) {
        final used = {for (final j in _journeys.entries) j.value['_goalKey']};
        await dropUnsynced(goals, keep: used);
      }
    }
  }

  Future<void> applyIds(List<Map<String, dynamic>> ids) => applyServerIdsTo(goals, ids);
}
