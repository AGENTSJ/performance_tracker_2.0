import 'package:flutter_test/flutter_test.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/fatigue.service.dart';

String dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

var _nextId = 1;

/// A logged set with a unique id, as the backend gives every log.
TrackEntry entry(DateTime date, int reps) =>
    TrackEntry(id: _nextId++, entryDate: date, value: reps);

Workout workout(String name, Map<String, double> volumes, List<TrackEntry> entries) {
  return Workout(
    name: name,
    sets: [WorkSet(value: 20, history: entries, pr: 0, enabled: true)],
    desc: '',
    volumes: [
      for (final v in volumes.entries)
        WorkoutVolume(muscleName: v.key, volume: v.value),
    ],
  );
}

void main() {
  final day = DateTime(2026, 11, 26);
  final bench1 = entry(day.add(const Duration(hours: 9)), 10);
  final fly = entry(day.add(const Duration(hours: 10)), 12);
  final bench2 = entry(day.add(const Duration(hours: 11)), 8);
  final yesterday = entry(day.subtract(const Duration(hours: 5)), 9);

  final bench = workout('Bench', {'Chest': 1, 'Triceps': 0.5}, [bench1, bench2]);
  final flyW = workout('Fly', {'Chest': 0.8}, [fly]);
  final rows = workout('Rows', {'Back': 1}, [yesterday]);

  FatigueCalculator calc() => FatigueCalculator([bench, flyW, rows], dateKey);

  test('first set of the day has no fatigue before it', () {
    expect(calc().fatigueBefore(bench1), isEmpty);
    expect(calc().contextFor(bench1, bench), 0);
  });

  test('fatigue before a set sums only earlier sets of that day', () {
    // bench1 (chest 1, triceps 0.5) + fly (chest 0.8), from current volumes.
    final before = calc().fatigueBefore(bench2);
    expect(before['Chest'], closeTo(1.8, 1e-9));
    expect(before['Triceps'], closeTo(0.5, 1e-9));
    // chest 1.8 + triceps 0.5
    expect(calc().contextFor(bench2, bench), closeTo(2.3, 1e-9));
  });

  test('each set adds its workout\'s current volumes', () {
    flyW.volumes.first.volume = 0.5;
    addTearDown(() => flyW.volumes.first.volume = 0.8);
    expect(calc().fatigueBefore(bench2)['Chest'], closeTo(1.5, 1e-9));
  });

  test('one identical earlier set is one equivalent set', () {
    final s1 = entry(day.add(const Duration(hours: 9)), 10);
    final s2 = entry(day.add(const Duration(hours: 10)), 9);
    final press = workout('Press', {'Chest': 1, 'Front Deltoid': 0.5}, [s1, s2]);
    final c = FatigueCalculator([press], dateKey);
    // chest 1 + front deltoid 0.5, equal to the workout's total volume.
    expect(c.contextFor(s2, press), 1.5);
  });

  test('context ignores muscles the set does not work', () {
    final s1 = entry(day.add(const Duration(hours: 9)), 10);
    final s2 = entry(day.add(const Duration(hours: 10)), 9);
    final curl = workout('Curl', {'Biceps': 1}, [s1]);
    final press = workout('Press', {'Chest': 1, 'Front Deltoid': 0.5}, [s2]);
    final c = FatigueCalculator([curl, press], dateKey);
    expect(c.contextFor(s2, press), 0);
  });

  test('daily fatigue sums every set of the day', () {
    final today = calc().dailyFatigue(day);
    expect(today['Chest'], closeTo(2.8, 1e-9));
    expect(today['Triceps'], closeTo(1.0, 1e-9));
    expect(calc().dailyFatigue(yesterday.entryDate), {'Back': 1.0});
  });

  test('removed entries stop counting', () {
    bench.sets.first.history.remove(bench1);
    addTearDown(() => bench.sets.first.history.insert(0, bench1));
    expect(calc().fatigueBefore(bench2)['Chest'], closeTo(0.8, 1e-9));
    expect(calc().fatigueBefore(bench2).containsKey('Triceps'), isFalse);
  });

  test('past days exclude today, most recent first', () {
    final past = calc().pastDays(before: day.add(const Duration(hours: 12)));
    expect(past.map((d) => d.date), [DateTime(2026, 11, 25)]);
  });

  test('a log from the API keeps its date and orders by save time', () {
    final log = TrackEntry.fromApi({
      'id': 7,
      'workoutSetId': 1,
      'logDate': '2026-11-28T00:00:00Z',
      'value': 8,
      'createdAt': '2026-11-28T13:24:55.539732+05:30',
    });
    expect(log.id, 7);
    expect(
      DateTime(log.entryDate.year, log.entryDate.month, log.entryDate.day),
      DateTime(2026, 11, 28),
    );
  });
}
