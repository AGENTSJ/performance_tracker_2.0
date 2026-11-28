import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/food.model.dart';

/// The food catalog: `/nutrition/foods`. App default foods are visible to
/// everyone; custom foods only to their owner.
class FoodRepository {
  final _api = locator<ApiClient>();

  /// Active foods, or those whose name matches [search].
  Future<List<Food>> getFoods({String? search}) async {
    final query = search?.trim();
    final data = await _api.get(
      '/nutrition/foods',
      query: {'search': (query == null || query.isEmpty) ? null : query},
    );
    return asJsonList(data).map(Food.fromApi).toList();
  }

  Future<Food> getFood(int id) async {
    final data = await _api.get('/nutrition/foods/$id');
    return Food.fromApi(data as Map<String, dynamic>);
  }

  /// Adds [food] to the user's catalog and returns it as stored (with ids and
  /// its grams serving).
  Future<Food> addFood(Food food) async {
    final data = await _api.post('/nutrition/foods', food.toCreateRequest());
    return Food.fromApi(data as Map<String, dynamic>);
  }

  /// Removes a custom food (soft delete: logged days keep it).
  Future<void> removeFood(int id) async {
    await _api.delete('/nutrition/foods/$id');
  }
}
