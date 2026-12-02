import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';

/// Daily steps synced from the device: `/activity/steps`.
class ActivityRepository {
  final _api = locator<ApiClient>();

  /// Saves the step total of each date, overwriting what's stored.
  Future<void> syncSteps(Map<DateTime, int> stepsByDate) async {
    if (stepsByDate.isEmpty) return;
    await _api.post('/activity/steps/sync', {
      'days': [
        for (final e in stepsByDate.entries)
          {'date': apiDate(e.key), 'steps': e.value},
      ],
    });
  }

  /// Synced steps from [from] to [to] (inclusive), by DATE_KEY. Dates never
  /// synced are missing.
  Future<Map<String, int>> getSteps(DateTime from, DateTime to) async {
    final data = await _api.get(
      '/activity/steps',
      query: {'from': apiDate(from), 'to': apiDate(to)},
    );
    return {
      for (final a in asJsonList(data))
        apiDate(parseApiDate(a['activityDate'] as String)): a['steps'] as int,
    };
  }
}
