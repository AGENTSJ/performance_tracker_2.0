import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/repositories/routine.repository.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';

class SummaryDTO<T> {
  DateTime? recentUpdate;
  T data;
  SummaryDTO({required this.recentUpdate, required this.data});
}

/// Custom routines (`/routines`) and the session of each date (`/sessions`,
/// shown as the day's routine).
class RoutineService {
  final _routineRepo = locator<RoutineRepository>();
  final _workService = locator<WorkoutService>();
  final _commonService = locator<CommonService>();

  List<Routine>? _customRoutines;

  // ---------------------------------------------------------------------------
  // Custom routines
  // ---------------------------------------------------------------------------

  /// The user's custom routines, in their order.
  Future<List<Routine>> getAllCustomRoutines({bool refresh = false}) async {
    if (!refresh && _customRoutines != null) return _customRoutines!;
    _customRoutines = await _routineRepo.getRoutines();
    return _customRoutines!;
  }

  /// Same as [getAllCustomRoutines].
  Future<List<Routine>> getAllRoutines() => getAllCustomRoutines();

  Future<Routine> getRoutineById(int id) => _routineRepo.getRoutine(id);

  /// Creates a custom routine. Throws an ApiException (conflict) when the
  /// name is taken.
  Future<Routine> addRoutine(Routine routine) async {
    final created = await _routineRepo.addRoutine(routine);
    _customRoutines?.add(created);
    return created;
  }

  /// Saves a custom routine's name, description and ordered workouts, and
  /// updates [routine] with what was stored.
  Future<Routine> updateRoutine(Routine routine) async {
    final saved = await _routineRepo.updateRoutine(routine);
    routine
      ..name = saved.name
      ..desc = saved.desc
      ..workoutsIds = saved.workoutsIds
      ..workouts = saved.workouts;
    _customRoutines = null;
    return routine;
  }

  Future<void> removeRoutine(Routine routine) async {
    await _routineRepo.removeRoutine(routine.id);
    _customRoutines?.removeWhere((r) => r.id == routine.id);
  }

  /// Saves the order of the custom routines.
  Future<void> reorderRoutines(List<Routine> routines) async {
    await _routineRepo.reorderRoutines(routines.map((r) => r.id).toList());
    _customRoutines = List.of(routines);
  }

  // ---------------------------------------------------------------------------
  // Sessions (a date's routine)
  // ---------------------------------------------------------------------------

  String _sessionName(DateTime date) => _commonService.getDateString(date);

  /// [date]'s session; an unsaved empty one (id 0) if nothing was added.
  Future<Routine> getDayRoutine(DateTime date) =>
      _routineRepo.getSession(date, _sessionName(date));

  /// A page of past sessions, newest first: all of them, or those in
  /// [filter].
  Future<Paged<Routine>> getPastSessions({SessionFilter? filter, int page = 1}) =>
      _routineRepo.getSessions(_sessionName, filter: filter, page: page);

  /// Adds [workoutIds] to [date]'s session (creating it) and returns it.
  Future<Routine> addWorkoutsToDay(DateTime date, List<int> workoutIds) {
    return _routineRepo.addSessionWorkouts(date, workoutIds, _sessionName(date));
  }

  /// Takes [workoutId] out of [date]'s session and returns it.
  Future<Routine> removeWorkoutFromDay(DateTime date, int workoutId) {
    return _routineRepo.removeSessionWorkout(date, workoutId, _sessionName(date));
  }

  // ---------------------------------------------------------------------------
  // Workouts of a routine
  // ---------------------------------------------------------------------------

  /// [routine]'s workouts, in order, with the user's sets. Workouts since
  /// removed from the catalog are still listed for sessions.
  Future<List<Workout>> getRoutinesWorkouts(Routine routine) async {
    final all = await _workService.getAllWorkouts();
    final byId = {for (final w in all) w.id: w};
    final workouts = <Workout>[];
    for (final listed in routine.workouts) {
      final cached = byId[listed.id];
      if (cached != null) {
        workouts.add(cached);
      } else if (!routine.isCustom) {
        workouts.add(listed);
      }
    }
    return workouts;
  }

  /// Volume per muscle of [routine]: each workout's volume times its enabled
  /// sets.
  Future<List<WorkoutVolume>> getRoutinesVolume(Routine routine) async {
    List<WorkoutVolume> volumes = [];
    var workouts = await getRoutinesWorkouts(routine);
    for (var work in workouts) {
      final enabledSets = work.sets.isEmpty
          ? work.activeSetCount
          : work.sets.where((set) => set.enabled).length;
      for (var vol in work.volumes) {
        var presentVol = _getVolumeByName(vol.muscleName, volumes);
        if (presentVol == null) {
          volumes.add(
            WorkoutVolume(
              muscleName: vol.muscleName,
              volume: vol.volume * enabledSets,
            ),
          );
        } else {
          presentVol.volume += vol.volume * enabledSets;
        }
      }
    }
    return volumes;
  }

  WorkoutVolume? _getVolumeByName(String name, List<WorkoutVolume> volumes) {
    for (var vol in volumes) {
      if (vol.muscleName == name) {
        return vol;
      }
    }
    return null;
  }

  /// Forgets cached routines (on sign-out).
  void invalidate() {
    _customRoutines = null;
  }
}
