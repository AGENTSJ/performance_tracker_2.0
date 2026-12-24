import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/repositories/activity.repository.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';

/// Journeys, kept on the device (synced through `/datasync`). A journey
/// record points at its goal by local key (`_goalKey`). Progress is computed
/// on the device from the food log, steps and profiles, the way the backend
/// did it.
class JourneyRepository {
  final store = SyncBox(SyncCollection.journeys);
  final _goals = SyncBox(SyncCollection.goals);
  final _meta = SyncBox(SyncCollection.meta);
  final _days = SyncBox(SyncCollection.days);
  final _foods = SyncBox(SyncCollection.foods);
  final _profiles = SyncBox(SyncCollection.profiles);
  final _activities = SyncBox(SyncCollection.activities);

  /// A goal within this many kg of the start weight is a maintenance journey.
  static const maintenanceWeightToleranceKg = 0.5;

  /// A day within this percentage of maintenance counts as adhered.
  static const maintenanceAdherencePercent = 10;

  /// The ongoing journey, or null.
  Future<Journey?> getActiveJourney() async {
    final e = _ongoing();
    return e == null ? null : _journey(e.key as int, e.value);
  }

  /// All journeys, most recently started first.
  Future<List<Journey>> getAllJourneys() async {
    final list = [
      for (final e in store.entries)
        if (e.value['active'] == true) e,
    ]..sort((a, b) {
        final c = (b.value['startDate'] as String).compareTo(a.value['startDate'] as String);
        return c != 0 ? c : (b.key as int).compareTo(a.key as int);
      });
    return [for (final e in list) _journey(e.key as int, e.value)];
  }

  /// Starts a journey on [startDate] against the active goal.
  Future<Journey> startJourney(DateTime startDate) async {
    if (_ongoing() != null) throw _conflict('A journey is already ongoing');
    final goalKey = _meta.get('activeGoal')?['key'];
    if (goalKey == null || _goals.get(goalKey) == null) throw _conflict('Set a goal before starting a journey');
    final key = await store.add({
      '_goalKey': goalKey,
      'startDate': apiDate(startDate),
      'tillDate': null,
      'stoppingReason': null,
      'journeyState': JourneyStatus.onProgress.apiValue,
      'active': true,
    });
    return _journey(key, store.get(key)!);
  }

  /// Saves [stepsByDate] and returns the ongoing journey with fresh progress.
  Future<Journey> logJourney(Map<DateTime, int> stepsByDate) async {
    final e = _ongoing() ?? (throw _conflict('No journey is ongoing'));
    await locator<ActivityRepository>().syncSteps(stepsByDate);
    return _journey(e.key as int, e.value);
  }

  /// Ends the journey as failed.
  Future<Journey> stopJourney(int id, DateTime tillDate, String reason) =>
      _end(id, JourneyStatus.failed, tillDate, reason.trim());

  /// Ends the journey as succeeded.
  Future<Journey> completeJourney(int id, DateTime tillDate) =>
      _end(id, JourneyStatus.completed, tillDate, null);

  /// Removes an ended journey (soft delete until synced).
  Future<void> deleteJourney(int id) async {
    final r = store.get(id);
    if (r == null || r['active'] != true) throw _notFound();
    if (r['journeyState'] == JourneyStatus.onProgress.apiValue) throw _conflict('Stop the journey before removing it');
    r['active'] = false;
    await store.put(id, r);
  }

  Future<Journey> _end(int id, JourneyStatus status, DateTime tillDate, String? reason) async {
    final r = store.get(id);
    if (r == null || r['active'] != true) throw _notFound();
    if (r['journeyState'] != JourneyStatus.onProgress.apiValue) throw _conflict('Journey has already ended');
    final till = apiDate(tillDate);
    if (till.compareTo(r['startDate'] as String) < 0) {
      throw ApiException(code: 'VALIDATION_FAILED', status: 400, message: 'Validation failed', fields: {'tillDate': 'must not be before the start date'});
    }
    r
      ..['journeyState'] = status.apiValue
      ..['tillDate'] = till
      ..['stoppingReason'] = reason;
    await store.put(id, r);
    return _journey(id, r);
  }

  MapEntry<Object?, Map<String, dynamic>>? _ongoing() => store.entries
      .where((e) => e.value['active'] == true && e.value['journeyState'] == JourneyStatus.onProgress.apiValue)
      .firstOrNull;

  static ApiException _conflict(String message) => ApiException(code: 'CONFLICT', status: 409, message: message);
  static ApiException _notFound() => ApiException(code: 'NOT_FOUND', status: 404, message: 'Journey not found');

  // -------------------------------------------------------------------------
  // Progress
  // -------------------------------------------------------------------------

  Journey _journey(int key, Map<String, dynamic> r) {
    final goalKey = r['_goalKey'];
    final goal = _goals.get(goalKey) ?? const {};
    final start = parseApiDate(r['startDate'] as String);
    final till = r['tillDate'] == null ? null : parseApiDate(r['tillDate'] as String);
    final profiles = _profileList();
    final startProfile = _latestBy(profiles, _endOf(start));
    final json = {
      'id': key,
      'startDate': r['startDate'],
      'tillDate': r['tillDate'],
      'journeyState': r['journeyState'],
      'stoppingReason': r['stoppingReason'],
      'goal': {...goal, 'id': goalKey ?? 0, 'createdAt': goal['createdAt'] ?? DateTime.now().toUtc().toIso8601String()},
      'startPhysicalProfile': startProfile == null ? null : {...startProfile, 'id': 0},
    };
    return Journey.fromApi({
      ...json,
      'progress': _progress(start, till, goal, startProfile, profiles),
    });
  }

  /// The journey's progress (see JourneyProgress), in the API's JSON shape.
  Map<String, dynamic> _progress(
    DateTime start,
    DateTime? till,
    Map<String, dynamic> goal,
    Map<String, dynamic>? startProfile,
    List<Map<String, dynamic>> profiles,
  ) {
    final user = _meta.get('user');
    final days = _journeyDays(start, till, profiles, user);
    var steps = 0;
    for (final d in days) {
      steps += d.steps;
    }
    final progress = <String, dynamic>{'loggedDays': days.length, 'stepsWalked': steps};

    // The mode is fixed by the weight the journey started at; without a
    // profile then, the first logged day's weight.
    final startWeight = startProfile == null
        ? days.firstOrNull?.weight
        : toDouble(startProfile['weight']);
    if (startWeight == null) return progress;
    final mode = _mode(startWeight, toDouble(goal['targetWeight']), toDouble(goal['calorieChangeGoal']));
    progress['mode'] = mode.name;

    var caloriesChange = 0.0;
    var adhered = 0;
    for (final d in days) {
      final maintenance = d.maintenanceCalories();
      if (maintenance == null) return progress; // calories and adherence stay null
      final eaten = d.calories;
      if (mode == JourneyMode.cut) caloriesChange += maintenance - eaten;
      if (mode == JourneyMode.bulk) caloriesChange += eaten - maintenance;
      if (maintenance > 0 && (eaten - maintenance).abs() / maintenance * 100 <= maintenanceAdherencePercent) adhered++;
    }
    progress['caloriesChangeAchieved'] = caloriesChange;
    progress['adheredDays'] = adhered;
    return progress;
  }

  static JourneyMode _mode(double startWeight, double targetWeight, double calorieChangeGoal) {
    if ((targetWeight - startWeight).abs() <= maintenanceWeightToleranceKg || calorieChangeGoal == 0) {
      return JourneyMode.maintenance;
    }
    return targetWeight < startWeight ? JourneyMode.cut : JourneyMode.bulk;
  }

  /// The days from [start] to [till] (inclusive; open when null) with food
  /// logged, oldest first.
  List<_JourneyDay> _journeyDays(DateTime start, DateTime? till, List<Map<String, dynamic>> profiles, Map<String, dynamic>? user) {
    final from = apiDate(start);
    final to = till == null ? null : apiDate(till);
    final keys = _days.keys.cast<String>().where((k) => k.compareTo(from) >= 0 && (to == null || k.compareTo(to) <= 0)).toList()
      ..sort();
    final dob = user?['dateOfBirth'] == null ? null : parseApiDate(user!['dateOfBirth'] as String);
    final result = <_JourneyDay>[];
    for (final k in keys) {
      var protein = 0.0, carbohydrate = 0.0, fat = 0.0;
      var anyFood = false;
      for (final m in asJsonList(_days.get(k)!['meals'])) {
        for (final lf in asJsonList(m['loggedFoods'])) {
          final food = _foods.get(lf['_foodKey']);
          if (food == null) continue;
          anyFood = true;
          final serving = asJsonList(food['servings']).where((s) => s['servingsName'] == lf['servingName']).firstOrNull;
          final grams = toDouble(lf['quantity']) * toDouble(serving?['inGrams'] ?? 1);
          for (final macro in asJsonList(food['macros'])) {
            final v = toDouble(macro['value']) * grams / 100;
            switch (macro['nutrient']) {
              case 'protein':
                protein += v;
              case 'carbohydrate':
                carbohydrate += v;
              case 'fat':
                fat += v;
            }
          }
        }
      }
      if (!anyFood) continue;
      final date = parseApiDate(k);
      // The body on a day: the latest profile made by its end, else the
      // first one after it.
      final profile = _latestBy(profiles, _endOf(date)) ?? profiles.firstOrNull;
      result.add(_JourneyDay(
        date: date,
        protein: protein,
        carbohydrate: carbohydrate,
        fat: fat,
        steps: _activities.get(k)?['steps'] as int? ?? 0,
        weight: profile == null ? null : toDouble(profile['weight']),
        height: profile == null ? null : toDouble(profile['height']),
        isMale: user?['gender'] == 'male',
        dateOfBirth: dob,
      ));
    }
    return result;
  }

  /// Profiles, oldest first.
  List<Map<String, dynamic>> _profileList() => [for (final e in _profiles.entries) e.value]
    ..sort((a, b) => (a['createdAt'] as String).compareTo(b['createdAt'] as String));

  static DateTime _endOf(DateTime date) => DateTime(date.year, date.month, date.day + 1);

  /// The latest of [profiles] (oldest first) made before [end], or null.
  static Map<String, dynamic>? _latestBy(List<Map<String, dynamic>> profiles, DateTime end) {
    Map<String, dynamic>? best;
    for (final p in profiles) {
      if (DateTime.parse(p['createdAt'] as String).isBefore(end)) best = p;
    }
    return best;
  }

  // -------------------------------------------------------------------------
  // Sync
  // -------------------------------------------------------------------------

  /// Journeys changed after [since], as upload records.
  List<Map<String, dynamic>> pendingRecords(DateTime? since) => [
    for (final e in store.changedAfter(since))
      if (_goals.refTo(e.value['_goalKey']) case final goal?)
        {
          'clientId': e.value['clientId'],
          'id': e.value['id'] ?? 0,
          'goal': goal,
          'startDate': e.value['startDate'],
          'tillDate': e.value['tillDate'],
          'stoppingReason': e.value['stoppingReason'],
          'journeyState': e.value['journeyState'],
          'active': e.value['active'] ?? true,
        },
  ];

  /// Applies journeys from sync-down (after goals); a journey changed on the
  /// device after [since] keeps its local version.
  Future<void> applyDown(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = store.keyOf(clientId: rec['clientId'] as String?, id: rec['id'] as int?);
      final local = key == null ? null : store.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      final goalKey = _goals.keyOfRef(rec['goal'] as Map<String, dynamic>?);
      if (goalKey == null) continue;
      final record = <String, dynamic>{
        'clientId': rec['clientId'] ?? local?['clientId'] ?? newClientId(),
        'id': rec['id'],
        '_goalKey': goalKey,
        'startDate': rec['startDate'],
        'tillDate': rec['tillDate'],
        'stoppingReason': rec['stoppingReason'],
        'journeyState': rec['journeyState'],
        'active': rec['active'],
      };
      if (key == null) {
        final newKey = await store.add(record);
        final stored = store.get(newKey)!..remove('_updatedAt');
        await store.put(newKey, stored, touch: false);
      } else {
        await store.put(key, record, touch: false);
      }
    }
  }

  Future<void> applyIds(List<Map<String, dynamic>> ids) => applyServerIdsTo(store, ids);

  /// Drops deleted journeys that are synced (unchanged after [since]).
  Future<void> purgeDeleted(DateTime? since) async {
    for (final e in store.entries.toList()) {
      if (e.value['active'] == false && !isChangedAfter(e.value, since)) await store.delete(e.key!);
    }
  }
}

/// One day of a journey with food logged: what was eaten and the body that
/// day.
class _JourneyDay {
  final DateTime date;
  final double protein;
  final double carbohydrate;
  final double fat;
  final int steps;
  final double? weight;
  final double? height;
  final bool isMale;
  final DateTime? dateOfBirth;

  _JourneyDay({
    required this.date,
    required this.protein,
    required this.carbohydrate,
    required this.fat,
    required this.steps,
    required this.weight,
    required this.height,
    required this.isMale,
    required this.dateOfBirth,
  });

  /// Kcal eaten: protein and carbohydrate 4 kcal/g, fat 9 kcal/g.
  double get calories => 4 * protein + 4 * carbohydrate + 9 * fat;

  /// Kcal burned: BMR (Mifflin-St Jeor) + 150 NEAT + thermic effect of food
  /// + walking (steps, at least 3500, at 0.5 s per step and 3 kcal per
  /// minute). Null without a date of birth or a profile.
  double? maintenanceCalories() {
    final w = weight, h = height, dob = dateOfBirth;
    if (w == null || h == null || dob == null) return null;
    var age = date.year - dob.year;
    if (date.month < dob.month || (date.month == dob.month && date.day < dob.day)) age--;
    var bmr = 10 * w + 6.25 * h - 5 * age;
    bmr += isMale ? 5 : -161;
    const neat = 150;
    final thermicEffect = 1.2 * protein + 0.4 * carbohydrate + 0.27 * fat;
    final s = steps < 3500 ? 3500 : steps;
    final walkingMinutes = (s + 1) ~/ 2 ~/ 60;
    return bmr + neat + thermicEffect + walkingMinutes * 3;
  }
}
