import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/repositories/routine.repository.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/src/features/Workout/services/fatigue.service.dart';

/// The workout catalog with the user's sets and their logs.
///
/// Every workout and set is loaded once (`GET /workouts` + `GET /sets`) and
/// cached, because fatigue and progression need all of them. Mutations go to
/// the API and then update the cached objects in place, so screens holding a
/// [Workout] or [WorkSet] see the change. [changes] ticks after each one.
class WorkoutService {
  var routineRepo = locator<RoutineRepository>();
  var commonService = locator<CommonService>();

  List<Workout>? _workouts;
  Future<List<Workout>>? _loading;

  /// Incremented after every change to workouts or sets.
  final ValueNotifier<int> changes = ValueNotifier(0);

  /// Every active workout (defaults and custom), with the user's sets.
  Future<List<Workout>> getAllWorkouts({bool refresh = false}) {
    if (!refresh && _workouts != null) return Future.value(_workouts!);
    if (!refresh && _loading != null) return _loading!;
    final loading = _load();
    _loading = loading;
    return loading.whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
  }

  Future<List<Workout>> _load() async {
    final results = await Future.wait([
      routineRepo.getWorkouts(),
      routineRepo.getSets(),
    ]);
    final workouts = results[0] as List<Workout>;
    _attachSets(workouts, results[1] as List<WorkSet>);
    _workouts = workouts;
    return workouts;
  }

  static void _attachSets(List<Workout> workouts, List<WorkSet> sets) {
    final byWorkout = <int, List<WorkSet>>{};
    for (final set in sets) {
      byWorkout.putIfAbsent(set.workoutId, () => []).add(set);
    }
    for (final workout in workouts) {
      workout.sets = byWorkout[workout.id] ?? [];
      workout.sets.sort((a, b) => a.value.compareTo(b.value));
    }
  }

  /// The cached workouts, if loaded. Prefer [getAllWorkouts].
  List<Workout>? get cachedWorkouts => _workouts;

  /// A workout with its sets. Workouts removed from the catalog (still in
  /// old sessions) are fetched on their own; null if it doesn't exist.
  Future<Workout?> getWorkOutById(int id) async {
    final workouts = await getAllWorkouts();
    final cached = workouts.where((w) => w.id == id).firstOrNull;
    if (cached != null) return cached;
    try {
      final workout = await routineRepo.getWorkout(id);
      workout.sets = await routineRepo.getSets(workoutId: id);
      return workout;
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  /// Loads [workout]'s note and percentage drop (the list endpoint doesn't
  /// include them) into it.
  Future<Workout> loadDetails(Workout workout) async {
    if (!workout.isStored) return workout;
    final details = await routineRepo.getWorkout(workout.id);
    workout
      ..note = details.note
      ..percentDrop = details.percentDrop;
    return workout;
  }

  /// Cached workouts whose name starts with or contains [name].
  Future<List<Workout>> searchWorkoutByName(String name) async {
    final query = name.trim().toLowerCase();
    final workouts = await getAllWorkouts();
    if (query.isEmpty) return workouts;
    final startsWith = <Workout>[];
    final contains = <Workout>[];
    for (final w in workouts) {
      final n = w.name.toLowerCase();
      if (n.startsWith(query)) {
        startsWith.add(w);
      } else if (n.contains(query)) {
        contains.add(w);
      }
    }
    return [...startsWith, ...contains];
  }

  /// Adds a custom workout. A name already in use gets a numeric suffix.
  Future<Workout> addWorkout(Workout workout) async {
    Workout created;
    try {
      created = await routineRepo.addWorkout(workout);
    } on ApiException catch (e) {
      if (!e.isConflict) rethrow;
      workout.name = '${workout.name} ${DateTime.now().millisecondsSinceEpoch % 10000}';
      created = await routineRepo.addWorkout(workout);
    }
    created.sets = [];
    _workouts?.add(created);
    _changed();
    return created;
  }

  /// Saves a custom workout's name, description and volumes, and its note
  /// and percentage drop (which every workout can have, defaults too).
  Future<void> updateWorkout(Workout workout) async {
    if (!workout.isDefault) {
      final saved = await routineRepo.updateWorkout(workout);
      workout
        ..name = saved.name
        ..desc = saved.desc
        ..volumes = saved.volumes;
    }
    _changed();
  }

  /// Saves the user's note on [workout]; blank removes it.
  Future<void> saveNote(Workout workout, String note) async {
    await routineRepo.saveNote(workout.id, note);
    workout.note = note.trim().isEmpty ? null : note;
    _changed();
  }

  /// Sets [workout]'s percentage drop; null resets it to the app default.
  Future<void> setPercentDrop(Workout workout, double? percentDrop) async {
    await routineRepo.setPercentDrop(workout.id, percentDrop);
    workout.percentDrop = percentDrop;
    _changed();
  }

  /// Removes a custom workout. Its fatigue disappears with its logs.
  Future<void> removeWorkout(Workout workout) async {
    await routineRepo.removeWorkout(workout.id);
    _workouts?.removeWhere((w) => w.id == workout.id);
    _changed();
  }

  /// Adds a set at [weight] kg to [workout]. Weights are unique per workout.
  Future<WorkSet> addSet(Workout workout, double weight) async {
    final set = await routineRepo.addSet(workout.id, weight);
    workout.sets.add(set);
    workout.sets.sort((a, b) => a.value.compareTo(b.value));
    workout.activeSetCount = workout.sets.where((s) => s.enabled).length;
    _changed();
    return set;
  }

  /// Enables or disables [set].
  Future<void> setSetEnabled(Workout workout, WorkSet set, bool enabled) async {
    _apply(set, await routineRepo.setSetEnabled(set.id, enabled));
    workout.activeSetCount = workout.sets.where((s) => s.enabled).length;
    _changed();
  }

  /// Removes [set] from [workout] along with its logs.
  Future<void> removeSet(Workout workout, WorkSet set) async {
    await routineRepo.removeSet(set.id);
    workout.sets.remove(set);
    workout.activeSetCount = workout.sets.where((s) => s.enabled).length;
    _changed();
  }

  /// Logs [repVal] reps on [set] for today, replacing today's log if there
  /// is one.
  Future<void> trackRep(Workout workout, WorkSet set, int repVal) async {
    _apply(set, await routineRepo.logSet(set.id, DateTime.now(), repVal));
    _changed();
  }

  /// Whether [set] already has an entry tracked for today.
  bool isTrackedToday(WorkSet set) {
    final now = DateTime.now();
    return set.history.any((e) => isSameDay(e.entryDate, now));
  }

  /// Removes today's log of [set]. The backend recomputes its PR.
  Future<bool> clearTodayRep(Workout workout, WorkSet set) async {
    if (!isTrackedToday(set)) return false;
    _apply(set, await routineRepo.removeSetLog(set.id, DateTime.now()));
    _changed();
    return true;
  }

  /// Copies the saved [from] into the cached [set], keeping its identity.
  void _apply(WorkSet set, WorkSet from) {
    set
      ..id = from.id
      ..workoutId = from.workoutId
      ..value = from.value
      ..enabled = from.enabled
      ..pr = from.pr
      ..history = from.history;
  }

  void _changed() => changes.value++;

  /// Forgets the cache (on sign-out, or to force a reload).
  void invalidate() {
    _workouts = null;
    _loading = null;
  }

  /// Whether [workout]'s fatigue-adjusted reps over [entries] are rising,
  /// flat or falling. [fatigue] defaults to one built from the cache, which
  /// must be loaded ([getAllWorkouts]).
  WorkSetProgression getWorkSetProgression(
    Workout workout,
    List<TrackEntry> entries, {
    FatigueCalculator? fatigue,
  }) {
    final List<double> reps = [];
    final totalEntries = entries.length;
    if (totalEntries < 2) return WorkSetProgression.stale;
    fatigue ??= FatigueCalculator(
      _workouts ?? [workout],
      commonService.getDateKey,
    );
    var sumOfReps = 0.0;
    var sumOfCounts = 0.0;
    for (var i = 0; i < totalEntries; i++) {
      final entry = entries[i];
      final adjustedRep = workout.getFatigueAdjustedReps(
        fatigue.contextFor(entry, workout),
        entry.value,
      );
      reps.add(adjustedRep);
      sumOfReps += adjustedRep;
      sumOfCounts += i + 1;
    }
    // Mean Y -> Mean of Reps
    // Mean X -> Mean of Count
    final meanY = (sumOfReps / totalEntries);
    final meanX = (sumOfCounts / totalEntries);

    // Slope calculation

    var num = 0.0;
    var deno = 0.0;
    for (var i = 1; i < totalEntries + 1; i++) {
      final rep = reps[i - 1];
      num += ((i - meanX) * (rep - meanY));
      deno += pow(i - meanX, 2);
    }

    final slope = (num / deno);
    final intercept = meanY - (slope * meanX);

    // Confidence (R squared)
    var rNum = 0.0;
    var rDeno = 0.0;

    for (var i = 1; i < totalEntries + 1; i++) {
      final rep = reps[i - 1];
      final yIntercept = (slope * i) + intercept;
      rNum += pow(rep - yIntercept, 2);
      rDeno += pow(rep - meanY, 2);
    }

    final confidence = 1 - (rNum / rDeno);

    if (slope > 0.05 && confidence > 0.5) {
      return WorkSetProgression.progressing;
    }
    if (slope < -0.05 && confidence > 0.5) {
      return WorkSetProgression.regressing;
    }
    return WorkSetProgression.stale;
  }

  bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

enum WorkSetProgression {
  progressing("Progressing"),
  stale("Stale"),
  regressing("Regressing");

  final String value;
  const WorkSetProgression(this.value);
}
