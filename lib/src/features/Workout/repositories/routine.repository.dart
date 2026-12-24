import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';
import 'package:performance_tracker/src/features/Nutrition/repositories/food.repository.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';

/// Workouts, sets, custom routines and per-date sessions, kept on the device
/// (synced through `/datasync`).
///
/// Workouts, sets and routines are keyed by local key (the app's `id`);
/// sessions by date (`yyyy-MM-dd`). Records point at workouts by local key
/// (`_workoutKey`, `workouts`). A workout record also holds the user's note
/// and percentage drop, each with its own change time (`_noteUpdatedAt`,
/// `_dropUpdatedAt`) since they sync separately from the workout.
class RoutineRepository {
  final workouts = SyncBox(SyncCollection.workouts);
  final sets = SyncBox(SyncCollection.sets);
  final routines = SyncBox(SyncCollection.routines);
  final sessions = SyncBox(SyncCollection.sessions);

  // ---------------------------------------------------------------------------
  // Workouts
  // ---------------------------------------------------------------------------

  /// Active default and custom workouts (without sets) by name, or the 50
  /// best matches of [search].
  Future<List<Workout>> getWorkouts({String? search}) async {
    final query = (search ?? '').trim().toLowerCase();
    final counts = _activeSetCounts();
    final matches = <(int, String, Workout)>[];
    for (final e in workouts.entries) {
      if (e.value['active'] != true) continue;
      final name = (e.value['name'] as String).toLowerCase();
      final rank = query.isEmpty ? 0 : _rank(name, query);
      if (rank < 0) continue;
      matches.add((rank, name, _workout(e.key as int, e.value, counts)));
    }
    matches.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    return matches.take(query.isEmpty ? matches.length : 50).map((m) => m.$3).toList();
  }

  static int _rank(String name, String query) {
    if (name.startsWith(query)) return 0;
    if (' $name'.contains(' $query')) return 1;
    if (name.contains(query)) return 2;
    return -1;
  }

  /// A workout with the user's note and percentage drop (without sets),
  /// active or not.
  Future<Workout> getWorkout(int id) async {
    final r = workouts.get(id) ?? (throw _notFound('Workout'));
    return _workout(id, r, _activeSetCounts());
  }

  Future<Workout> addWorkout(Workout workout) async {
    final req = workout.toRequest();
    final key = await workouts.add({
      'isDefault': false,
      'name': req['name'],
      'description': req['description'],
      'imageUrl': req['imageUrl'],
      'active': true,
      'volumes': req['volumes'],
    });
    return getWorkout(key);
  }

  /// Replaces a custom workout's name, description and volumes.
  Future<Workout> updateWorkout(Workout workout) async {
    final r = workouts.get(workout.id);
    if (r == null || r['isDefault'] == true || r['active'] != true) throw _notFound('Workout');
    final req = workout.toRequest();
    r
      ..['name'] = req['name']
      ..['description'] = req['description']
      ..['imageUrl'] = req['imageUrl']
      ..['volumes'] = req['volumes'];
    await workouts.put(workout.id, r);
    return getWorkout(workout.id);
  }

  /// Removes a custom workout (soft delete: sessions and sets keep it).
  Future<void> removeWorkout(int id) async {
    final r = workouts.get(id);
    if (r == null || r['isDefault'] == true || r['active'] != true) throw _notFound('Workout');
    r['active'] = false;
    await workouts.put(id, r);
  }

  /// Saves the user's note; a blank note removes it.
  Future<void> saveNote(int workoutId, String note) async {
    final r = workouts.get(workoutId) ?? (throw _notFound('Workout'));
    r['note'] = note.trim().isEmpty ? null : note;
    r['_noteUpdatedAt'] = nowStamp();
    await workouts.put(workoutId, r, touch: false);
  }

  /// Sets the percentage drop (0 to <100), or resets it to the app default
  /// when [percentDrop] is null.
  Future<void> setPercentDrop(int workoutId, double? percentDrop) async {
    final r = workouts.get(workoutId) ?? (throw _notFound('Workout'));
    r['percentageDrop'] = percentDrop;
    r['_dropUpdatedAt'] = nowStamp();
    await workouts.put(workoutId, r, touch: false);
  }

  /// Active (enabled, not deleted) set count per workout key.
  Map<int, int> _activeSetCounts() {
    final counts = <int, int>{};
    for (final s in sets.entries) {
      if (s.value['deleted'] == true || s.value['isActive'] != true) continue;
      final w = s.value['_workoutKey'] as int;
      counts[w] = (counts[w] ?? 0) + 1;
    }
    return counts;
  }

  Workout _workout(int key, Map<String, dynamic> r, Map<int, int> setCounts) => Workout.fromApi({
    'id': key,
    'userId': r['isDefault'] == true ? null : 0,
    'name': r['name'],
    'description': r['description'],
    'imageUrl': r['imageUrl'],
    'volumes': r['volumes'] ?? const [],
    'percentageDrop': r['percentageDrop'],
    'note': r['note'],
    'activeSetCount': setCounts[key] ?? 0,
  });

  // ---------------------------------------------------------------------------
  // Sets
  // ---------------------------------------------------------------------------

  /// The user's sets of [workoutId], or all their sets when null, with logs,
  /// by workout then lightest first.
  Future<List<WorkSet>> getSets({int? workoutId}) async {
    final list = [
      for (final e in sets.entries)
        if (e.value['deleted'] != true && (workoutId == null || e.value['_workoutKey'] == workoutId))
          _set(e.key as int, e.value),
    ];
    list.sort((a, b) {
      if (a.workoutId != b.workoutId) return a.workoutId.compareTo(b.workoutId);
      if (a.value != b.value) return a.value.compareTo(b.value);
      return a.id.compareTo(b.id);
    });
    return list;
  }

  /// Adds a set at [weight] kg.
  Future<WorkSet> addSet(int workoutId, double weight) async {
    if (workouts.get(workoutId) == null) throw _notFound('Workout');
    final key = await sets.add({
      '_workoutKey': workoutId,
      'value': weight,
      'isActive': true,
      'deleted': false,
      'logs': [],
    });
    return _set(key, sets.get(key)!);
  }

  Future<WorkSet> setSetEnabled(int setId, bool enabled) async {
    final r = _liveSet(setId);
    r['isActive'] = enabled;
    await sets.put(setId, r);
    return _set(setId, r);
  }

  /// Removes a set and its logs (soft delete until synced).
  Future<void> removeSet(int setId) async {
    final r = _liveSet(setId);
    r['deleted'] = true;
    await sets.put(setId, r);
  }

  /// Logs [reps] on [date] (replacing that date's log); returns the set.
  Future<WorkSet> logSet(int setId, DateTime date, int reps) async {
    final r = _liveSet(setId);
    if (r['isActive'] != true) {
      throw ApiException(code: 'CONFLICT', status: 409, message: 'Set is disabled');
    }
    final day = apiDate(date);
    final logs = asJsonList(r['logs']).where((l) => l['logDate'] != day).toList()
      ..add({'logDate': day, 'value': reps, '_savedAt': DateTime.now().toUtc().toIso8601String()});
    r['logs'] = logs;
    await sets.put(setId, r);
    return _set(setId, r);
  }

  /// Removes [date]'s log; returns the set.
  Future<WorkSet> removeSetLog(int setId, DateTime date) async {
    final r = _liveSet(setId);
    final day = apiDate(date);
    final logs = asJsonList(r['logs']);
    if (!logs.any((l) => l['logDate'] == day)) throw _notFound('Log');
    r['logs'] = logs.where((l) => l['logDate'] != day).toList();
    await sets.put(setId, r);
    return _set(setId, r);
  }

  Map<String, dynamic> _liveSet(int id) {
    final r = sets.get(id);
    if (r == null || r['deleted'] == true) throw _notFound('Set');
    return r;
  }

  WorkSet _set(int key, Map<String, dynamic> r) {
    final logs = asJsonList(r['logs']);
    var pr = 0;
    for (final l in logs) {
      if ((l['value'] as int) > pr) pr = l['value'] as int;
    }
    return WorkSet.fromApi({
      'id': key,
      'workoutId': r['_workoutKey'],
      'value': r['value'],
      'isActive': r['isActive'],
      'pr': pr,
      'logs': [
        for (final l in logs)
          {
            'id': 0,
            'logDate': l['logDate'],
            'value': l['value'],
            // When it was saved, for the time of day; logs from the server
            // only have their date.
            'createdAt': l['_savedAt'] ?? '${l['logDate']}T00:00:00',
          },
      ],
    });
  }

  // ---------------------------------------------------------------------------
  // Routines
  // ---------------------------------------------------------------------------

  /// The user's custom routines, in order, with workouts.
  Future<List<Routine>> getRoutines() async {
    final list = [
      for (final e in routines.entries)
        if (e.value['active'] == true) e,
    ]..sort((a, b) {
        final pa = a.value['position'] as int, pb = b.value['position'] as int;
        return pa != pb ? pa.compareTo(pb) : (a.key as int).compareTo(b.key as int);
      });
    final counts = _activeSetCounts();
    return [for (final e in list) _routine(e.key as int, e.value, counts)];
  }

  Future<Routine> getRoutine(int id) async {
    final r = routines.get(id);
    if (r == null || r['active'] != true) throw _notFound('Routine');
    return _routine(id, r, _activeSetCounts());
  }

  /// Creates a routine at the end. Names are unique (conflict otherwise).
  Future<Routine> addRoutine(Routine routine) async {
    final name = routine.name.trim();
    _checkRoutineName(name, null);
    var position = 0;
    for (final r in routines.entries) {
      final p = r.value['position'] as int;
      if (p >= position) position = p + 1;
    }
    final key = await routines.add({
      'name': name,
      'description': routine.desc,
      'position': position,
      'active': true,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'workouts': _uniqueIds(routine.workoutsIds),
    });
    return getRoutine(key);
  }

  /// Replaces the routine's name, description and ordered workouts.
  Future<Routine> updateRoutine(Routine routine) async {
    final r = routines.get(routine.id);
    if (r == null || r['active'] != true) throw _notFound('Routine');
    final name = routine.name.trim();
    _checkRoutineName(name, routine.id);
    r
      ..['name'] = name
      ..['description'] = routine.desc
      ..['workouts'] = _uniqueIds(routine.workoutsIds);
    await routines.put(routine.id, r);
    return getRoutine(routine.id);
  }

  Future<void> reorderRoutines(List<int> routineIds) async {
    for (var i = 0; i < routineIds.length; i++) {
      final r = routines.get(routineIds[i]);
      if (r == null || r['position'] == i) continue;
      r['position'] = i;
      await routines.put(routineIds[i], r);
    }
  }

  Future<void> removeRoutine(int id) async {
    final r = routines.get(id);
    if (r == null || r['active'] != true) throw _notFound('Routine');
    r['active'] = false;
    await routines.put(id, r);
  }

  void _checkRoutineName(String name, int? exceptKey) {
    final lower = name.toLowerCase();
    for (final e in routines.entries) {
      if (e.key == exceptKey || e.value['active'] != true) continue;
      if ((e.value['name'] as String).toLowerCase() == lower) {
        throw ApiException(code: 'CONFLICT', status: 409, message: 'Routine with this name already exists');
      }
    }
  }

  static List<int> _uniqueIds(List<int> ids) => ids.toSet().toList();

  Routine _routine(int key, Map<String, dynamic> r, Map<int, int> counts) => Routine.fromApi({
    'id': key,
    'name': r['name'],
    'description': r['description'],
    'createdAt': r['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
    'workouts': _workoutsJson((r['workouts'] as List).cast<int>(), counts),
  });

  /// The workouts with local keys [keys] in the API's JSON shape (missing
  /// ones left out).
  List<Map<String, dynamic>> _workoutsJson(List<int> keys, Map<int, int> counts) => [
    for (final k in keys)
      if (workouts.get(k) case final w?)
        {
          'id': k,
          'userId': w['isDefault'] == true ? null : 0,
          'name': w['name'],
          'description': w['description'],
          'imageUrl': w['imageUrl'],
          'volumes': w['volumes'] ?? const [],
          'percentageDrop': w['percentageDrop'],
          'note': w['note'],
          'activeSetCount': counts[k] ?? 0,
        },
  ];

  // ---------------------------------------------------------------------------
  // Sessions (what was trained on a date)
  // ---------------------------------------------------------------------------

  /// [date]'s session; an unsaved empty one (id 0) if none yet.
  Future<Routine> getSession(DateTime date, String name) async {
    final key = apiDate(date);
    return _session(key, sessions.get(key), name);
  }

  /// A page of stored sessions, newest first: all of them, or those in
  /// [filter].
  Future<Paged<Routine>> getSessions(
    String Function(DateTime date) nameOf, {
    SessionFilter? filter,
    int page = 1,
  }) async {
    final prefix = filter == null
        ? ''
        : [
            filter.year.toString().padLeft(4, '0'),
            if (filter.month != null) filter.month.toString().padLeft(2, '0'),
            if (filter.day != null) filter.day.toString().padLeft(2, '0'),
          ].join('-');
    final keys = sessions.keys.cast<String>().where((k) => k.startsWith(prefix)).toList()
      ..sort((a, b) => b.compareTo(a));
    final start = (page - 1) * pageLimit;
    final items = [
      for (final k in keys.skip(start).take(pageLimit))
        _session(k, sessions.get(k), nameOf(parseApiDate(k))),
    ];
    return Paged(
      items: items,
      page: page,
      limit: pageLimit,
      totalPages: (keys.length / pageLimit).ceil(),
      totalRecords: keys.length,
    );
  }

  /// Appends [workoutIds] to [date]'s session, creating it if needed.
  /// Workouts already in it are skipped.
  Future<Routine> addSessionWorkouts(
    DateTime date,
    List<int> workoutIds,
    String name,
  ) async {
    final key = apiDate(date);
    final r = sessions.get(key) ?? {'date': key, 'id': 0, 'workouts': []};
    final list = (r['workouts'] as List).cast<int>().toList();
    for (final id in workoutIds) {
      if (!list.contains(id)) list.add(id);
    }
    r['workouts'] = list;
    await sessions.put(key, r);
    return _session(key, r, name);
  }

  Future<Routine> removeSessionWorkout(
    DateTime date,
    int workoutId,
    String name,
  ) async {
    final key = apiDate(date);
    final r = sessions.get(key);
    final list = r == null ? <int>[] : (r['workouts'] as List).cast<int>().toList();
    if (!list.remove(workoutId)) throw _notFound('Workout in this session');
    r!['workouts'] = list;
    await sessions.put(key, r);
    return _session(key, r, name);
  }

  Routine _session(String key, Map<String, dynamic>? r, String name) => Routine.fromSessionApi({
    // Any non-zero id marks a stored session; the app doesn't use its value.
    'id': r == null ? 0 : -1,
    'dateKey': key,
    'workouts': r == null ? const [] : _workoutsJson((r['workouts'] as List).cast<int>(), _activeSetCounts()),
  }, name);

  static ApiException _notFound(String what) =>
      ApiException(code: 'NOT_FOUND', status: 404, message: '$what not found');

  // ---------------------------------------------------------------------------
  // Sync
  // ---------------------------------------------------------------------------

  /// The user's own workouts changed after [since], as upload records.
  List<Map<String, dynamic>> pendingWorkouts(DateTime? since) => [
    for (final e in workouts.changedAfter(since))
      if (e.value['isDefault'] != true)
        {
          'clientId': e.value['clientId'],
          'id': e.value['id'] ?? 0,
          'name': e.value['name'],
          'description': e.value['description'] ?? '',
          'imageUrl': e.value['imageUrl'],
          'active': e.value['active'] ?? true,
          'volumes': e.value['volumes'] ?? const [],
        },
  ];

  /// Notes changed after [since] (null = cleared).
  List<Map<String, dynamic>> pendingNotes(DateTime? since) => [
    for (final e in workouts.entries)
      if (e.value['_noteUpdatedAt'] != null && isChangedAfter(e.value, since, field: '_noteUpdatedAt'))
        {'workout': workouts.refTo(e.key), 'note': e.value['note']},
  ];

  /// Percentage drops changed after [since] (null = cleared).
  List<Map<String, dynamic>> pendingDrops(DateTime? since) => [
    for (final e in workouts.entries)
      if (e.value['_dropUpdatedAt'] != null && isChangedAfter(e.value, since, field: '_dropUpdatedAt'))
        {'workout': workouts.refTo(e.key), 'percentageDrop': e.value['percentageDrop']},
  ];

  /// Sets changed after [since], with all their logs.
  List<Map<String, dynamic>> pendingSets(DateTime? since) => [
    for (final e in sets.changedAfter(since))
      if (workouts.refTo(e.value['_workoutKey']) case final workout?)
        {
          'clientId': e.value['clientId'],
          'id': e.value['id'] ?? 0,
          'workout': workout,
          'value': e.value['value'],
          'isActive': e.value['isActive'] ?? true,
          'deleted': e.value['deleted'] ?? false,
          'logs': [
            for (final l in asJsonList(e.value['logs'])) {'logDate': l['logDate'], 'value': l['value']},
          ],
        },
  ];

  /// Routines changed after [since], with their workouts in order.
  List<Map<String, dynamic>> pendingRoutines(DateTime? since) => [
    for (final e in routines.changedAfter(since))
      {
        'clientId': e.value['clientId'],
        'id': e.value['id'] ?? 0,
        'name': e.value['name'],
        'description': e.value['description'] ?? '',
        'position': e.value['position'] ?? 0,
        'active': e.value['active'] ?? true,
        'workouts': [
          for (final k in (e.value['workouts'] as List).cast<int>())
            if (workouts.refTo(k) case final ref?) ref,
        ],
      },
  ];

  /// Sessions changed after [since], with their workouts in order.
  List<Map<String, dynamic>> pendingSessions(DateTime? since) => [
    for (final e in sessions.changedAfter(since))
      {
        'date': e.key,
        'workouts': [
          for (final k in (e.value['workouts'] as List).cast<int>())
            if (workouts.refTo(k) case final ref?) ref,
        ],
      },
  ];

  /// Applies workouts from sync-down; a workout changed on the device after
  /// [since] keeps its local version. The note and drop stay as they are.
  Future<void> applyDownWorkouts(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = workouts.keyOf(clientId: rec['clientId'] as String?, id: rec['id'] as int?);
      final local = key == null ? null : workouts.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      final record = {
        ...?local,
        ...rec,
        'clientId': rec['clientId'] ?? local?['clientId'] ?? newClientId(),
      };
      await _putDown(workouts, key, record);
    }
  }

  /// Applies notes from sync-down, unless changed on the device after [since].
  Future<void> applyDownNotes(List<Map<String, dynamic>> records, DateTime? since) =>
      _applyDownWorkoutField(records, since, 'note', '_noteUpdatedAt');

  /// Applies percentage drops from sync-down, unless changed on the device
  /// after [since].
  Future<void> applyDownDrops(List<Map<String, dynamic>> records, DateTime? since) =>
      _applyDownWorkoutField(records, since, 'percentageDrop', '_dropUpdatedAt');

  Future<void> _applyDownWorkoutField(List<Map<String, dynamic>> records, DateTime? since, String field, String stamp) async {
    for (final rec in records) {
      final key = workouts.keyOfRef(rec['workout'] as Map<String, dynamic>?);
      if (key == null) continue;
      final r = workouts.get(key)!;
      if (r[stamp] != null && isChangedAfter(r, since, field: stamp)) continue;
      r[field] = rec[field];
      await workouts.put(key, r, touch: false);
    }
  }

  /// Applies sets from sync-down (after workouts); a set changed on the
  /// device after [since] keeps its local version.
  Future<void> applyDownSets(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = sets.keyOf(clientId: rec['clientId'] as String?, id: rec['id'] as int?);
      final local = key == null ? null : sets.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      final workoutKey = workouts.keyOfRef(rec['workout'] as Map<String, dynamic>?);
      if (workoutKey == null) continue;
      // Keep the save time of logs the device already has.
      final savedAt = {
        for (final l in asJsonList(local?['logs'])) l['logDate']: l['_savedAt'],
      };
      await _putDown(sets, key, {
        'clientId': rec['clientId'] ?? local?['clientId'] ?? newClientId(),
        'id': rec['id'],
        '_workoutKey': workoutKey,
        'value': rec['value'],
        'isActive': rec['isActive'],
        'deleted': rec['deleted'],
        'logs': [
          for (final l in asJsonList(rec['logs']))
            {'logDate': l['logDate'], 'value': l['value'], if (savedAt[l['logDate']] != null) '_savedAt': savedAt[l['logDate']]},
        ],
      });
    }
  }

  /// Applies routines from sync-down (after workouts); a routine changed on
  /// the device after [since] keeps its local version.
  Future<void> applyDownRoutines(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = routines.keyOf(clientId: rec['clientId'] as String?, id: rec['id'] as int?);
      final local = key == null ? null : routines.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      await _putDown(routines, key, {
        'clientId': rec['clientId'] ?? local?['clientId'] ?? newClientId(),
        'id': rec['id'],
        'name': rec['name'],
        'description': rec['description'],
        'position': rec['position'],
        'active': rec['active'],
        'createdAt': rec['createdAt'],
        'workouts': _workoutKeys(rec['workouts']),
      });
    }
  }

  /// Applies sessions from sync-down (after workouts); a session changed on
  /// the device after [since] keeps its local version.
  Future<void> applyDownSessions(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = rec['date'] as String;
      final local = sessions.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      await sessions.put(key, {'date': key, 'id': rec['id'], 'workouts': _workoutKeys(rec['workouts'])}, touch: false);
    }
  }

  List<int> _workoutKeys(Object? refs) => [
    for (final ref in asJsonList(refs))
      if (workouts.keyOfRef(ref) case final int k) k,
  ];

  /// Stores a record from the server under [key], or as a new record, without
  /// marking it changed.
  static Future<void> _putDown(SyncBox box, Object? key, Map<String, dynamic> record) async {
    record.remove('_updatedAt');
    if (key == null) {
      final newKey = await box.add(record);
      final stored = box.get(newKey)!..remove('_updatedAt');
      await box.put(newKey, stored, touch: false);
    } else {
      await box.put(key, record, touch: false);
    }
  }

  /// Stores the server IDs sync-up returned.
  Future<void> applyWorkoutIds(List<Map<String, dynamic>> ids) => applyServerIds(workouts, ids);
  Future<void> applySetIds(List<Map<String, dynamic>> ids) => applyServerIds(sets, ids);
  Future<void> applyRoutineIds(List<Map<String, dynamic>> ids) => applyServerIds(routines, ids);

  /// Drops deleted sets and routines that are synced (nothing pending after
  /// [since]); workouts stay, since sessions and sets point at them.
  Future<void> purgeDeleted(DateTime? since) async {
    for (final e in sets.entries.toList()) {
      if (e.value['deleted'] == true && !isChangedAfter(e.value, since)) await sets.delete(e.key!);
    }
    for (final e in routines.entries.toList()) {
      if (e.value['active'] == false && !isChangedAfter(e.value, since)) await routines.delete(e.key!);
    }
  }
}
