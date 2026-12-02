import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';

/// Journeys: `/journey-and-goals/journeys`. Progress is computed by the
/// backend on every read.
class JourneyRepository {
  final _api = locator<ApiClient>();

  /// The ongoing journey, or null.
  Future<Journey?> getActiveJourney() async {
    final data = await _api.get('/journey-and-goals/journeys/active');
    return data == null ? null : Journey.fromApi(data as Map<String, dynamic>);
  }

  /// All journeys, most recently started first.
  Future<List<Journey>> getAllJourneys() async {
    final data = await _api.get('/journey-and-goals/journeys');
    return asJsonList(data).map(Journey.fromApi).toList();
  }

  /// Starts a journey on [startDate] against the active goal.
  Future<Journey> startJourney(DateTime startDate) async {
    final data = await _api.post('/journey-and-goals/journeys', {
      'startDate': apiDate(startDate),
    });
    return Journey.fromApi(data as Map<String, dynamic>);
  }

  /// Syncs [stepsByDate] and returns the ongoing journey with fresh progress.
  Future<Journey> logJourney(Map<DateTime, int> stepsByDate) async {
    final data = await _api.post('/journey-and-goals/journeys/active/log', {
      'days': [
        for (final e in stepsByDate.entries)
          {'date': apiDate(e.key), 'steps': e.value},
      ],
    });
    return Journey.fromApi(data as Map<String, dynamic>);
  }

  /// Ends the journey as failed.
  Future<Journey> stopJourney(int id, DateTime tillDate, String reason) async {
    final data = await _api.post('/journey-and-goals/journeys/$id/stop', {
      'tillDate': apiDate(tillDate),
      'stoppingReason': reason.trim(),
    });
    return Journey.fromApi(data as Map<String, dynamic>);
  }

  /// Ends the journey as succeeded.
  Future<Journey> completeJourney(int id, DateTime tillDate) async {
    final data = await _api.post('/journey-and-goals/journeys/$id/complete', {
      'tillDate': apiDate(tillDate),
    });
    return Journey.fromApi(data as Map<String, dynamic>);
  }

  /// Removes an ended journey.
  Future<void> deleteJourney(int id) async {
    await _api.delete('/journey-and-goals/journeys/$id');
  }
}
