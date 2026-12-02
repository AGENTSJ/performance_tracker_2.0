import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/food.model.dart';

/// The food catalog: `/nutrition/foods`. App default foods are visible to
/// everyone; custom foods only to their owner.
class FoodRepository {
  final _api = locator<ApiClient>();

  /// A page of active foods by name, or of those whose name matches [search]
  /// (best match first). With [myFoodsOnly] the app default foods are left
  /// out, so only foods the user created are listed.
  Future<Paged<Food>> getFoods({
    String? search,
    bool myFoodsOnly = false,
    int page = 1,
  }) async {
    final query = search?.trim();
    final data = await _api.get(
      '/nutrition/foods',
      query: {
        'search': (query == null || query.isEmpty) ? null : query,
        'myFoodsOnly': myFoodsOnly ? 'true' : null,
        ...pageQuery(page),
      },
    );
    return Paged.fromApi(data, Food.fromApi);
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
