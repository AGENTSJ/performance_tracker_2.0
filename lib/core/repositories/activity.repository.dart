import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';

/// Daily steps read from the device's health data, kept on the device
/// (synced through `/datasync`), one record per date (`yyyy-MM-dd`).
class ActivityRepository {
  final store = SyncBox(SyncCollection.activities);

  /// Saves the step total of each date, overwriting what's stored. Dates
  /// whose total didn't change are left alone, so they aren't uploaded again.
  Future<void> syncSteps(Map<DateTime, int> stepsByDate) async {
    for (final e in stepsByDate.entries) {
      final key = apiDate(e.key);
      if (store.get(key)?['steps'] == e.value) continue;
      await store.put(key, {'date': key, 'steps': e.value});
    }
  }

  /// Steps from [from] to [to] (inclusive), by DATE_KEY. Dates never saved
  /// are missing.
  Future<Map<String, int>> getSteps(DateTime from, DateTime to) async {
    final fromKey = apiDate(from);
    final toKey = apiDate(to);
    return {
      for (final k in store.keys.cast<String>())
        if (k.compareTo(fromKey) >= 0 && k.compareTo(toKey) <= 0) k: store.get(k)!['steps'] as int,
    };
  }

  // -------------------------------------------------------------------------
  // Sync
  // -------------------------------------------------------------------------

  /// Step totals changed after [since], as upload records.
  List<Map<String, dynamic>> pendingRecords(DateTime? since) => [
    for (final e in store.changedAfter(since)) {'date': e.key, 'steps': e.value['steps']},
  ];

  /// Applies step totals from sync-down; a date changed on the device after
  /// [since] keeps its local total.
  Future<void> applyDown(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = rec['date'] as String;
      final local = store.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      await store.put(key, {'date': key, 'steps': rec['steps']}, touch: false);
    }
  }
}
