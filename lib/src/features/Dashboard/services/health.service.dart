import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/repositories/activity.repository.dart';
import 'package:performance_tracker/core/services/common.service.dart';

/// Steps from the device's health data (Health Connect), synced to the
/// backend so other screens, journeys and reports can use them.
class HealthService {
  late Health _health;
  bool _authorized = false;
  bool Function()? authorized;
  final _commonService = locator<CommonService>();
  final _activityRepo = locator<ActivityRepository>();

  /// DATE_KEY -> steps last synced, so the same value isn't sent again.
  final Map<String, int> _synced = {};

  HealthService() {
    _health = Health();
    _health.configure();
    authorized = () => _authorized;
  }

  Future<bool> _makeHealthServiceAvailable() async {
    if (_authorized) return true;
    try {
      if (!(await _health.isHealthConnectAvailable())) {
        debugPrint('Health Connect not available.');
        return false;
      }
      _authorized = await _health.requestAuthorization(
        [HealthDataType.STEPS],
        permissions: [HealthDataAccess.READ_WRITE],
      );
    } catch (e) {
      debugPrint('Health Connect error: $e');
      _authorized = false;
    }
    return _authorized;
  }

  /// [date]'s steps. Read from the device when it's available (and synced
  /// to the backend); otherwise the steps last synced for that date.
  Future<int> getStepsByDate(DateTime date) async {
    final fromDevice = await _readDeviceSteps(date);
    if (fromDevice != null) {
      _sync({date: fromDevice});
      return fromDevice;
    }
    try {
      final synced = await _activityRepo.getSteps(date, date);
      return synced[_commonService.getDateKey(date)] ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Reads the last [days] days (today included) from the device and syncs
  /// them, so days the app wasn't opened reach the backend. Safe to call on
  /// every start; does nothing without Health Connect.
  Future<void> syncRecentSteps({int days = 7}) async {
    if (!await _makeHealthServiceAvailable()) return;
    final today = DateTime.now();
    final steps = <DateTime, int>{};
    for (var i = 0; i < days; i++) {
      final date = DateTime(today.year, today.month, today.day - i);
      final value = await _readDeviceSteps(date);
      if (value != null) steps[date] = value;
    }
    await _sync(steps);
  }

  /// Device steps for [date], or null when Health Connect isn't usable.
  Future<int?> _readDeviceSteps(DateTime date) async {
    if (!await _makeHealthServiceAvailable()) return null;
    try {
      final start = DateTime(date.year, date.month, date.day);
      final end = start.add(const Duration(hours: 23, minutes: 59));
      return await _health.getTotalStepsInInterval(start, end) ?? 0;
    } catch (e) {
      debugPrint('Reading steps failed: $e');
      return null;
    }
  }

  Future<void> _sync(Map<DateTime, int> steps) async {
    final changed = <DateTime, int>{
      for (final e in steps.entries)
        if (_synced[_commonService.getDateKey(e.key)] != e.value) e.key: e.value,
    };
    if (changed.isEmpty) return;
    try {
      await _activityRepo.syncSteps(changed);
      for (final e in changed.entries) {
        _synced[_commonService.getDateKey(e.key)] = e.value;
      }
    } catch (e) {
      // Steps are re-sent on the next read; nothing to show the user.
      debugPrint('Syncing steps failed: $e');
    }
  }

  Duration getMoveMin(int steps) {
    const secondToTakeAStep = 0.5;
    var totalSeconds = (steps * secondToTakeAStep).round();
    return Duration(seconds: totalSeconds);
  }

  Future<double> getMoveKm(DateTime date) async {
    const metersInOneStep = 0.762;
    var steps = await getStepsByDate(date);
    var totalMeters = (steps * metersInOneStep).round();
    return totalMeters / 1000;
  }
}
