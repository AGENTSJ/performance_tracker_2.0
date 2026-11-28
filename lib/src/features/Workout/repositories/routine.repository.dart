import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';

/// Workouts, sets, custom routines and per-date sessions: `/workouts`,
/// `/sets`, `/routines` and `/sessions`.
class RoutineRepository {
  final _api = locator<ApiClient>();

  // ---------------------------------------------------------------------------
  // Workouts
  // ---------------------------------------------------------------------------

  /// Default and custom workouts (without sets), or those matching [search].
  Future<List<Workout>> getWorkouts({String? search}) async {
    final query = search?.trim();
    final data = await _api.get(
      '/workouts',
      query: {'search': (query == null || query.isEmpty) ? null : query},
    );
    return asJsonList(data).map(Workout.fromApi).toList();
  }

  /// A workout with the user's note and percentage drop (without sets).
  Future<Workout> getWorkout(int id) async {
    final data = await _api.get('/workouts/$id');
    return Workout.fromApi(data as Map<String, dynamic>);
  }

  Future<Workout> addWorkout(Workout workout) async {
    final data = await _api.post('/workouts', workout.toRequest());
    return Workout.fromApi(data as Map<String, dynamic>);
  }

  /// Replaces a custom workout's name, description and volumes.
  Future<Workout> updateWorkout(Workout workout) async {
    final data = await _api.put('/workouts/${workout.id}', workout.toRequest());
    return Workout.fromApi(data as Map<String, dynamic>);
  }

  /// Removes a custom workout (soft delete: sessions keep it).
  Future<void> removeWorkout(int id) async {
    await _api.delete('/workouts/$id');
  }

  /// Saves the user's note; a blank note removes it.
  Future<void> saveNote(int workoutId, String note) async {
    await _api.put('/workouts/$workoutId/note', {'note': note});
  }

  /// Sets the percentage drop (0 to <100), or resets it to the app default
  /// when [percentDrop] is null.
  Future<void> setPercentDrop(int workoutId, double? percentDrop) async {
    if (percentDrop == null) {
      await _api.delete('/workouts/$workoutId/percentage-drop');
    } else {
      await _api.put('/workouts/$workoutId/percentage-drop', {
        'percentageDrop': percentDrop,
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Sets
  // ---------------------------------------------------------------------------

  /// The user's sets of [workoutId], or all their sets when null, with logs.
  Future<List<WorkSet>> getSets({int? workoutId}) async {
    final data = await _api.get(
      '/sets',
      query: {'workoutId': workoutId?.toString()},
    );
    return asJsonList(data).map(WorkSet.fromApi).toList();
  }

  /// Adds a set at [weight] kg. Weights are unique per workout.
  Future<WorkSet> addSet(int workoutId, double weight) async {
    final data = await _api.post('/sets', {
      'workoutId': workoutId,
      'value': weight,
    });
    return WorkSet.fromApi(data as Map<String, dynamic>);
  }

  Future<WorkSet> setSetEnabled(int setId, bool enabled) async {
    final data = await _api.put('/sets/$setId', {'isActive': enabled});
    return WorkSet.fromApi(data as Map<String, dynamic>);
  }

  /// Removes a set and its logs.
  Future<void> removeSet(int setId) async {
    await _api.delete('/sets/$setId');
  }

  /// Logs [reps] on [date] (replacing that date's log); returns the set.
  Future<WorkSet> logSet(int setId, DateTime date, int reps) async {
    final data = await _api.put('/sets/$setId/logs/${apiDate(date)}', {
      'value': reps,
    });
    return WorkSet.fromApi(data as Map<String, dynamic>);
  }

  /// Removes [date]'s log; returns the set.
  Future<WorkSet> removeSetLog(int setId, DateTime date) async {
    final data = await _api.delete('/sets/$setId/logs/${apiDate(date)}');
    return WorkSet.fromApi(data as Map<String, dynamic>);
  }

  // ---------------------------------------------------------------------------
  // Routines
  // ---------------------------------------------------------------------------

  /// The user's custom routines, in order, with workouts.
  Future<List<Routine>> getRoutines() async {
    final data = await _api.get('/routines');
    return asJsonList(data).map(Routine.fromApi).toList();
  }

  Future<Routine> getRoutine(int id) async {
    final data = await _api.get('/routines/$id');
    return Routine.fromApi(data as Map<String, dynamic>);
  }

  /// Creates a routine at the end. Names are unique (conflict otherwise).
  Future<Routine> addRoutine(Routine routine) async {
    final data = await _api.post('/routines', {
      'name': routine.name.trim(),
      'description': routine.desc,
      'workoutIds': routine.workoutsIds,
    });
    return Routine.fromApi(data as Map<String, dynamic>);
  }

  /// Replaces the routine's name, description and ordered workouts.
  Future<Routine> updateRoutine(Routine routine) async {
    final data = await _api.put('/routines/${routine.id}', {
      'name': routine.name.trim(),
      'description': routine.desc,
      'workoutIds': routine.workoutsIds,
    });
    return Routine.fromApi(data as Map<String, dynamic>);
  }

  Future<void> reorderRoutines(List<int> routineIds) async {
    await _api.put('/routines/order', {'routineIds': routineIds});
  }

  Future<void> removeRoutine(int id) async {
    await _api.delete('/routines/$id');
  }

  // ---------------------------------------------------------------------------
  // Sessions (what was trained on a date)
  // ---------------------------------------------------------------------------

  /// [date]'s session; an unsaved empty one (id 0) if none yet.
  Future<Routine> getSession(DateTime date, String name) async {
    final data = await _api.get('/sessions/${apiDate(date)}');
    return Routine.fromSessionApi(data as Map<String, dynamic>, name);
  }

  /// Stored sessions from [from] to [to] (at most 366 days), newest first.
  Future<List<Routine>> getSessions(
    DateTime from,
    DateTime to,
    String Function(DateTime date) nameOf,
  ) async {
    final data = await _api.get(
      '/sessions',
      query: {'from': apiDate(from), 'to': apiDate(to)},
    );
    return asJsonList(data)
        .map(
          (s) => Routine.fromSessionApi(
            s,
            nameOf(parseApiDate(s['dateKey'] as String)),
          ),
        )
        .toList();
  }

  /// Appends [workoutIds] to [date]'s session, creating it if needed.
  Future<Routine> addSessionWorkouts(
    DateTime date,
    List<int> workoutIds,
    String name,
  ) async {
    final data = await _api.post('/sessions/${apiDate(date)}/workouts', {
      'workoutIds': workoutIds,
    });
    return Routine.fromSessionApi(data as Map<String, dynamic>, name);
  }

  Future<Routine> removeSessionWorkout(
    DateTime date,
    int workoutId,
    String name,
  ) async {
    final data = await _api.delete(
      '/sessions/${apiDate(date)}/workouts/$workoutId',
    );
    return Routine.fromSessionApi(data as Map<String, dynamic>, name);
  }
}
