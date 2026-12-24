import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/auth/auth.service.dart';
import 'package:performance_tracker/core/repositories/activity.repository.dart';
import 'package:performance_tracker/core/repositories/day.repository.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';
import 'package:performance_tracker/core/repositories/userGoal.repository.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/core/sync/sync_prefs.dart';
import 'package:performance_tracker/src/features/Dashboard/repositories/journey.repository.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/src/features/Nutrition/repositories/food.repository.dart';
import 'package:performance_tracker/src/features/Workout/repositories/advice.repository.dart';
import 'package:performance_tracker/src/features/Workout/repositories/routine.repository.dart';
import 'package:performance_tracker/src/features/Workout/services/advice.service.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';

/// What one sync did.
class SyncSummary {
  /// Records received from the server.
  final int downloaded;

  /// Records sent to the server.
  final int uploaded;
  final DateTime finishedAt;

  const SyncSummary({required this.downloaded, required this.uploaded, required this.finishedAt});
}

/// The Sync button: brings the device and the backend in step.
///
/// The data lives on the device; a sync sends it to the server and brings
/// back what changed elsewhere (another phone, or an old app version still
/// using the per-feature endpoints). [sync] runs sync-down, then sync-up:
///
/// 1. Signs in if needed (sign-in is only required for syncing), and
///    registers the account on the server from the device's profile the
///    first time.
/// 2. `GET /datasync/down?since=` and applies it, aggregates in dependency
///    order. A record changed on the device since the last sync keeps its
///    local version (local wins); on the first sync into an existing
///    account the server's user, active profile and active goal win.
/// 3. Takes the name and email from the login.
/// 4. `POST /datasync/up` with everything changed on the device since the
///    last sync, and stores the server IDs it returns.
/// 5. Drops records deleted on the device that are now synced, and saves the
///    sync times (see [SyncPrefs]).
///
/// Both requests are safe to retry: uploads are matched by client ID.
class SyncService {
  final _api = locator<ApiClient>();
  final _auth = locator<AuthService>();
  final _prefs = locator<SyncPrefs>();

  FoodRepository get _foods => locator<FoodRepository>();
  DayRepository get _days => locator<DayRepository>();
  RoutineRepository get _routines => locator<RoutineRepository>();
  UserRepository get _user => locator<UserRepository>();
  UserGoalRepository get _goals => locator<UserGoalRepository>();
  JourneyRepository get _journeys => locator<JourneyRepository>();
  AdviceRepository get _advices => locator<AdviceRepository>();
  ActivityRepository get _activities => locator<ActivityRepository>();

  /// The server may be asleep; give it time to start.
  static const _timeout = Duration(minutes: 3);

  /// Whether a sync is running.
  final ValueNotifier<bool> syncing = ValueNotifier(false);

  /// When the last sync finished (device time), null before the first.
  final ValueNotifier<DateTime?> lastSynced = ValueNotifier(null);

  /// Loads [lastSynced]. Call once at startup.
  Future<void> init() async {
    lastSynced.value = (await _prefs.deviceTime)?.toLocal();
  }

  /// How many records wait to be uploaded.
  Future<int> pendingCount() async {
    final since = await _prefs.deviceTime;
    final up = _collect(since);
    var count = 0;
    for (final v in up.values) {
      if (v is List) count += v.length;
      if (v is Map) count++;
    }
    return count;
  }

  /// Runs a sync (see [SyncService]). Throws an [ApiException] when the
  /// server can't be reached or rejects the data, and whatever the login
  /// throws when sign-in is cancelled; nothing is lost either way, and the
  /// next sync retries.
  Future<SyncSummary> sync() async {
    if (syncing.value) throw ApiException(code: 'CONFLICT', message: 'A sync is already running');
    syncing.value = true;
    try {
      final summary = await _run();
      lastSynced.value = summary.finishedAt;
      _refreshServices();
      return summary;
    } finally {
      syncing.value = false;
    }
  }

  Future<SyncSummary> _run() async {
    // 1. Sign in and make sure the account exists on the server.
    if (!await _auth.restore()) await _auth.login();
    await _ensureRegistered();

    final since = await _prefs.serverTime;
    final deviceSince = await _prefs.deviceTime;
    final started = DateTime.now().toUtc();

    // 2. Down.
    final down = await _api.get(
      '/datasync/down',
      query: {'since': since?.toUtc().toIso8601String()},
      timeout: _timeout,
    ) as Map<String, dynamic>;
    final downloaded = await _applyDown(down, deviceSince);

    // 3. Name and email from the login.
    final hint = _auth.profileHint;
    await _user.setIdentity(name: hint?.name, email: hint?.email);

    // 4. Up.
    final up = _collect(deviceSince);
    var uploaded = 0;
    for (final v in up.values) {
      if (v is List) uploaded += v.length;
      if (v is Map) uploaded++;
    }
    if (uploaded > 0) {
      final res = await _api.post('/datasync/up', up, _timeout) as Map<String, dynamic>;
      await _applyIds(res['ids'] as Map<String, dynamic>);
    }

    // 5. Clean up and remember this sync.
    await _routines.purgeDeleted(started);
    await _journeys.purgeDeleted(started);
    await _advices.purgeDeleted(started);
    await _prefs.save(serverTime: DateTime.parse(down['serverTime'] as String), deviceTime: started);
    return SyncSummary(downloaded: downloaded, uploaded: uploaded, finishedAt: started.toLocal());
  }

  /// Registers the signed-in login on the server with the device's profile,
  /// if it isn't registered yet.
  Future<void> _ensureRegistered() async {
    try {
      await _api.get('/user/me', timeout: _timeout);
      return;
    } on ApiException catch (e) {
      if (!e.isNotRegistered) rethrow;
    }
    final me = await _user.getMe();
    final hint = _auth.profileHint;
    final email = (hint?.email ?? '').isNotEmpty ? hint!.email! : me['email'] as String;
    await _api.post('/user/me', {
      'name': (hint?.name ?? '').isNotEmpty ? hint!.name : me['name'],
      'email': email,
      'gender': me['gender'],
      'dateOfBirth': me['dateOfBirth'],
    }, _timeout);
  }

  /// Applies sync-down, records before the records pointing at them. Returns
  /// how many records came down.
  Future<int> _applyDown(Map<String, dynamic> down, DateTime? since) async {
    List<Map<String, dynamic>> list(String name) => asJsonList(down[name]);
    Map<String, dynamic>? one(String name) => down[name] as Map<String, dynamic>?;

    await _foods.applyDown(list('foods'), since);
    await _routines.applyDownWorkouts(list('workouts'), since);
    await _routines.applyDownNotes(list('workoutNotes'), since);
    await _routines.applyDownDrops(list('percentageDrops'), since);
    await _routines.applyDownSets(list('sets'), since);
    await _routines.applyDownRoutines(list('routines'), since);
    await _days.applyDown(list('days'), since);
    await _routines.applyDownSessions(list('sessions'), since);
    await _user.applyDown(user: one('user'), records: list('profiles'), activeProfile: one('activeProfile'), since: since);
    await _goals.applyDown(records: list('goals'), activeGoal: one('activeGoal'), since: since);
    await _journeys.applyDown(list('journeys'), since);
    await _advices.applyDown(list('advices'), since);
    await _activities.applyDown(list('activities'), since);

    var count = 0;
    for (final v in down.values) {
      if (v is List) count += v.length;
    }
    return count;
  }

  /// Everything changed on the device after [since], as the sync-up body.
  Map<String, dynamic> _collect(DateTime? since) => {
    'foods': _foods.pendingRecords(since),
    'workouts': _routines.pendingWorkouts(since),
    'workoutNotes': _routines.pendingNotes(since),
    'percentageDrops': _routines.pendingDrops(since),
    'sets': _routines.pendingSets(since),
    'routines': _routines.pendingRoutines(since),
    'days': _days.pendingRecords(since),
    'sessions': _routines.pendingSessions(since),
    'goals': _goals.pendingRecords(since),
    'profiles': _user.pendingProfiles(since),
    'journeys': _journeys.pendingRecords(since),
    'advices': _advices.pendingRecords(since),
    'activities': _activities.pendingRecords(since),
    if (_goals.pendingActiveGoal(since) case final ref?) 'activeGoal': ref,
    if (_user.pendingActiveProfile(since) case final ref?) 'activeProfile': ref,
    if (_user.pendingUser(since) case final user?) 'user': user,
  };

  Future<void> _applyIds(Map<String, dynamic> ids) async {
    List<Map<String, dynamic>> list(String name) => asJsonList(ids[name]);
    await _foods.applyIds(list('foods'));
    await _routines.applyWorkoutIds(list('workouts'));
    await _routines.applySetIds(list('sets'));
    await _routines.applyRoutineIds(list('routines'));
    await _goals.applyIds(list('goals'));
    await _user.applyIds(list('profiles'));
    await _journeys.applyIds(list('journeys'));
    await _advices.applyIds(list('advices'));
  }

  /// Makes every screen reload from the device after a sync.
  void _refreshServices() {
    locator<UserService>().getUserData(refresh: true).ignore();
    locator<UserGoalsService>().invalidate();
    locator<WorkoutService>().invalidate();
    locator<RoutineService>().invalidate();
    locator<AdviceService>().invalidate();
    locator<JourneyService>().invalidate();
    locator<DayService>().changes.value++;
  }
}
