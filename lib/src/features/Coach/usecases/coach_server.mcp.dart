import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/src/features/Workout/models/advice.model.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/advice.service.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';

/// A workout as the coach model describes it: the definition plus the set
/// weights it wants. Turned into backend workouts and sets by [CoachServerMcp].
class CoachWorkoutSpec {
  final String name;
  final String desc;
  final List<WorkoutVolume> volumes;

  /// Set weight (kg) -> whether it should be enabled.
  final Map<double, bool> sets;

  CoachWorkoutSpec({
    required this.name,
    required this.desc,
    required this.volumes,
    required this.sets,
  });

  /// Parses the coach's workout object. Muscle names are matched to
  /// [TRAINABLE_MUSCLES] (codes and the old "Shoulders" are accepted);
  /// unknown muscles are dropped. Set history is ignored: logs only come
  /// from the user.
  factory CoachWorkoutSpec.fromJson(Map<String, dynamic> json) {
    final volumes = <WorkoutVolume>[];
    for (final v in (json['volumes'] as List<dynamic>? ?? [])) {
      final map = v as Map<String, dynamic>;
      final muscle = Muscle.fromName('${map['muscleName'] ?? ''}');
      final volume = double.tryParse('${map['volume']}') ?? 0;
      if (muscle == null || volume <= 0) continue;
      volumes.add(WorkoutVolume(muscleName: muscle.displayName, volume: volume));
    }
    final sets = <double, bool>{};
    for (final s in (json['sets'] as List<dynamic>? ?? [])) {
      final map = s as Map<String, dynamic>;
      final weight = double.tryParse('${map['value']}');
      if (weight == null || weight < 0) continue;
      sets[weight] = map['enabled'] != false;
    }
    return CoachWorkoutSpec(
      name: '${json['name'] ?? 'Workout'}'.trim(),
      desc: '${json['desc'] ?? ''}',
      volumes: volumes,
      sets: sets,
    );
  }
}

/// The actions the coach can take on the user's data, all through the
/// backend-backed services.
class CoachServerMcp {
  final adviceService = locator<AdviceService>();
  final workoutService = locator<WorkoutService>();
  final routineService = locator<RoutineService>();

  /// Replaces every advice with [advices].
  Future<void> updateAdvices(List<Advice> advices) async {
    await adviceService.clearAllAdvices();
    for (final advice in advices) {
      await adviceService.createAdvice(advice);
    }
  }

  /// Creates a routine named [routineName] (made unique if taken) with the
  /// existing [workoutIds] followed by [newWorkouts], which are created.
  Future<void> addRoutine({
    required String routineName,
    required String routineDesc,
    List<CoachWorkoutSpec> newWorkouts = const [],
    List<int> workoutIds = const [],
  }) async {
    final ids = await _resolveWorkoutIds(workoutIds, newWorkouts);
    final existing = await routineService.getAllCustomRoutines(refresh: true);
    final name = _uniqueName(
      routineName.trim().isEmpty ? 'Coach routine' : routineName.trim(),
      existing.map((r) => r.name),
    );
    await routineService.addRoutine(
      Routine(
        name: name,
        workoutsIds: ids,
        createdAt: DateTime.now(),
        isCustom: true,
        desc: routineDesc,
      ),
    );
  }

  /// Sets routine [routineKey]'s workouts to [workoutIds] followed by
  /// [newWorkouts], which are created.
  Future<void> updateRoutine({
    required int routineKey,
    List<CoachWorkoutSpec> newWorkouts = const [],
    List<int> workoutIds = const [],
  }) async {
    final ids = await _resolveWorkoutIds(workoutIds, newWorkouts);
    final routine = await routineService.getRoutineById(routineKey);
    routine.workoutsIds = ids;
    await routineService.updateRoutine(routine);
  }

  /// Creates a custom workout with its sets; returns its id.
  Future<int> addWorkout(CoachWorkoutSpec spec) async {
    final workout = await workoutService.addWorkout(
      Workout(name: spec.name, sets: [], desc: spec.desc, volumes: spec.volumes),
    );
    await _applySets(workout, spec.sets);
    return workout.id;
  }

  /// Updates workout [id]: a custom workout's definition is replaced; an app
  /// default's definition is read-only, so its description becomes the
  /// user's note. Sets are added or enabled/disabled to match; sets the coach
  /// left out are kept as they are.
  Future<void> updateWorkout(int id, CoachWorkoutSpec spec) async {
    final workout = await workoutService.getWorkOutById(id);
    if (workout == null) return;
    if (workout.isDefault) {
      if (spec.desc.trim().isNotEmpty) {
        await workoutService.saveNote(workout, spec.desc);
      }
    } else {
      workout
        ..name = spec.name.isEmpty ? workout.name : spec.name
        ..desc = spec.desc
        ..volumes = spec.volumes.isEmpty ? workout.volumes : spec.volumes;
      await workoutService.updateWorkout(workout);
    }
    await _applySets(workout, spec.sets);
  }

  Future<void> _applySets(Workout workout, Map<double, bool> sets) async {
    for (final entry in sets.entries) {
      final existing =
          workout.sets.where((s) => s.value == entry.key).firstOrNull;
      if (existing == null) {
        final set = await workoutService.addSet(workout, entry.key);
        if (!entry.value) {
          await workoutService.setSetEnabled(workout, set, false);
        }
      } else if (existing.enabled != entry.value) {
        await workoutService.setSetEnabled(workout, existing, entry.value);
      }
    }
  }

  /// [workoutIds] that exist, in order, then the ids of [newWorkouts] once
  /// created. Duplicates are dropped.
  Future<List<int>> _resolveWorkoutIds(
    List<int> workoutIds,
    List<CoachWorkoutSpec> newWorkouts,
  ) async {
    final known = (await workoutService.getAllWorkouts()).map((w) => w.id).toSet();
    final ids = <int>[];
    for (final id in workoutIds) {
      if (known.contains(id) && !ids.contains(id)) ids.add(id);
    }
    for (final spec in newWorkouts) {
      final id = await addWorkout(spec);
      if (!ids.contains(id)) ids.add(id);
    }
    return ids;
  }

  static String _uniqueName(String name, Iterable<String> taken) {
    final lower = taken.map((t) => t.toLowerCase()).toSet();
    if (!lower.contains(name.toLowerCase())) return name;
    for (var i = 2; ; i++) {
      final candidate = '$name ($i)';
      if (!lower.contains(candidate.toLowerCase())) return candidate;
    }
  }

  Future<String> getKnowledgeBase() async {
    final results = await Future.wait([
      routineService.getAllCustomRoutines(refresh: true),
      workoutService.getAllWorkouts(refresh: true),
      adviceService.fetchAdvices(refresh: true),
    ]);
    final routines = results[0] as List<Routine>;
    final workouts = results[1] as List<Workout>;
    final advices = results[2] as List<Advice>;

    var routineRepresentation = "";
    for (var rout in routines) {
      routineRepresentation += await PromptInformation.getRoutineInformation(
        rout,
      );
    }
    var allWorkoutInfo = "";
    for (var workout in workouts) {
      allWorkoutInfo += "${PromptInformation.getWorkoutInformation(workout)}\n";
    }
    String adviceKnowledge =
    '''
    Volume is an indicator that is same as workout volume but disregard the rep aspect means the volume is calculated based on how much a muscle is affected or impacted by a certain workout ranging between 0 and 1 for an workout for an muscle group
    User has routines :\n
    $routineRepresentation
    all Workouts user has that may or may not be in routines (app default workouts can't be renamed or have their volumes changed) :\n
    $allWorkoutInfo
    Every advice has a status: onGoing (currently followed), worked or notWorked
    advices : ''';
    for (var adv in advices) {
      adviceKnowledge += "${adv.toJson()}\n";
    }
    return adviceKnowledge;
  }
}

class PromptInformation {
  static final _routineService = locator<RoutineService>();

  static Future<String> getRoutineInformation(Routine routine) async {
    var volumes = await _routineService.getRoutinesVolume(routine);
    var workouts = await _routineService.getRoutinesWorkouts(routine);
    var routineRep =
        "Routine Id:${routine.id}\n Routine name : ${routine.name}\n";

    routineRep += "Volume present in the routine : \n";
    for (var vol in volumes) {
      routineRep += "\t${vol.muscleName} ${vol.volume}\n";
    }
    routineRep += "Workouts inside this routine\n";
    for (var work in workouts) {
      var workoutRep = PromptInformation.getWorkoutInformation(work);
      routineRep += workoutRep;
    }
    return routineRep;
  }

  static String getWorkoutInformation(Workout workout) {
    var workoutRep =
        "\tWorkout Id : ${workout.id}\n Workout name : ${workout.name}${workout.isDefault ? ' (app default)' : ''}";
    var workVolume = workout.volumes;
    workoutRep += "\t\tWorkout contributes volume : \n";
    for (var vol in workVolume) {
      workoutRep += "\t${vol.muscleName} ${vol.volume}\n";
    }
    workoutRep += "\t\tWorkout has sets : \n";
    for (var set in workout.sets) {
      workoutRep += "\tSet kg ${set.value} is enabled ${set.enabled}\n";
    }
    return workoutRep;
  }
}
