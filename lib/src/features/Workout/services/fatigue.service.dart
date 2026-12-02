import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/src/features/Workout/models/fatigue.model.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';

/// Muscle fatigue, calculated from the logged sets.
///
/// Nothing is stored: every logged set adds its workout's muscle volumes to
/// its day. The fatigue before a set is the sum over the sets logged earlier
/// that day, and a day's fatigue is the sum over all of that day's sets.
class FatigueService {
  final _commonService = locator<CommonService>();

  // Looked up on use: WorkoutService also builds FatigueCalculators.
  WorkoutService get _workoutService => locator<WorkoutService>();

  /// A calculator over every workout and its logged sets. Build one and
  /// reuse it when calculating for many entries (a chart, a report).
  Future<FatigueCalculator> calculator({bool refresh = false}) async {
    final workouts = await _workoutService.getAllWorkouts(refresh: refresh);
    return FatigueCalculator(workouts, _commonService.getDateKey);
  }

  /// Fatigue accumulated on [date] (defaults to today), by muscle.
  Future<Map<String, double>> getDailyFatigue({DateTime? date}) async {
    return (await calculator()).dailyFatigue(date ?? DateTime.now());
  }

  /// Past days with fatigue (excluding today), most recent first. Pass
  /// [limit] to cap how many days are returned.
  Future<List<DailyFatigue>> getPastFatigueDays({int? limit}) async {
    return (await calculator()).pastDays(before: DateTime.now(), limit: limit);
  }

  /// Fatigue context for [entry]: see [FatigueCalculator.contextFor].
  Future<double> contextFor(TrackEntry entry, Workout workout) async {
    return (await calculator()).contextFor(entry, workout);
  }
}

/// [workout]'s muscle volumes as muscle name -> volume.
Map<String, double> volumesOf(Workout workout) {
  final volumes = <String, double>{};
  for (final vol in workout.volumes) {
    volumes[vol.muscleName] = (volumes[vol.muscleName] ?? 0) + vol.volume;
  }
  return volumes;
}

class _Tracked {
  final TrackEntry entry;
  final Workout workout;
  _Tracked(this.entry, this.workout);
}

/// Calculates fatigue from a snapshot of workouts and their logged sets.
/// Indexes every track entry by day once, so each calculation only looks at
/// one day's entries.
class FatigueCalculator {
  final String Function(DateTime) _dateKey;
  final Map<String, List<_Tracked>> _byDay = {};

  FatigueCalculator(Iterable<Workout> workouts, this._dateKey) {
    for (final workout in workouts) {
      for (final set in workout.sets) {
        for (final entry in set.history) {
          _byDay
              .putIfAbsent(_dateKey(entry.entryDate), () => [])
              .add(_Tracked(entry, workout));
        }
      }
    }
    for (final day in _byDay.values) {
      day.sort((a, b) => a.entry.entryDate.compareTo(b.entry.entryDate));
    }
  }

  /// The fatigue [entry] added: its workout's muscle volumes.
  Map<String, double> fatigueOf(TrackEntry entry, Workout workout) {
    return volumesOf(workout);
  }

  /// Fatigue accumulated on [entry]'s day before it was tracked, by muscle.
  Map<String, double> fatigueBefore(TrackEntry entry) {
    final total = <String, double>{};
    for (final tracked in _byDay[_dateKey(entry.entryDate)] ?? const []) {
      if (!tracked.entry.entryDate.isBefore(entry.entryDate)) break;
      if (tracked.entry.id == entry.id) continue;
      _addInto(total, fatigueOf(tracked.entry, tracked.workout));
    }
    return total;
  }

  /// How fatigued the muscles [entry] works were when it was tracked: the
  /// fatigue accumulated before it on each muscle the entry works.
  ///
  /// Divided by the workout's total volume, this is the number of equivalent
  /// sets of this workout already done (one identical earlier set gives 1).
  double contextFor(TrackEntry entry, Workout workout) {
    final before = fatigueBefore(entry);
    var context = 0.0;
    fatigueOf(entry, workout).forEach((muscle, volume) {
      if (volume > 0) context += before[muscle] ?? 0;
    });
    return context;
  }

  /// Fatigue accumulated on [date], by muscle.
  Map<String, double> dailyFatigue(DateTime date) {
    final total = <String, double>{};
    for (final tracked in _byDay[_dateKey(date)] ?? const []) {
      _addInto(total, fatigueOf(tracked.entry, tracked.workout));
    }
    return total;
  }

  /// Days before [before]'s day that have fatigue, most recent first.
  List<DailyFatigue> pastDays({required DateTime before, int? limit}) {
    final excludedKey = _dateKey(before);
    final days = <DailyFatigue>[];
    for (final entry in _byDay.entries) {
      if (entry.key == excludedKey || entry.value.isEmpty) continue;
      final date = entry.value.first.entry.entryDate;
      final fatigue = dailyFatigue(date);
      if (fatigue.isEmpty) continue;
      days.add(
        DailyFatigue(
          date: DateTime(date.year, date.month, date.day),
          muscleFatigue: fatigue,
        ),
      );
    }
    days.removeWhere((d) => !d.date.isBefore(before));
    days.sort((a, b) => b.date.compareTo(a.date));
    if (limit != null && days.length > limit) return days.sublist(0, limit);
    return days;
  }

  static void _addInto(Map<String, double> total, Map<String, double> add) {
    add.forEach((muscle, value) {
      total[muscle] = (total[muscle] ?? 0) + value;
    });
  }
}
