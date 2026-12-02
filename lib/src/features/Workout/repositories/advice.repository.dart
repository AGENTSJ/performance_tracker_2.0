import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/src/features/Workout/models/advice.model.dart';

/// Coaching advices: `/advices`.
class AdviceRepository {
  final _api = locator<ApiClient>();

  /// All of the user's advices, newest first.
  Future<List<Advice>> getAllAdvices() async {
    final data = await _api.get('/advices');
    return asJsonList(data).map(Advice.fromApi).toList();
  }

  Future<Advice> addAdvice(Advice advice) async {
    final data = await _api.post('/advices', advice.toCreateRequest());
    return Advice.fromApi(data as Map<String, dynamic>);
  }

  Future<Advice> updateStatus(int id, AdviceStatus status) async {
    final data = await _api.put('/advices/$id/status', {'status': status.name});
    return Advice.fromApi(data as Map<String, dynamic>);
  }

  Future<void> deleteAdvice(int id) async {
    await _api.delete('/advices/$id');
  }
}
