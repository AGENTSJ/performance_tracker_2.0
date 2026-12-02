import 'package:hive_flutter/adapters.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/db.dart';

/// The user's food log: `/nutrition/days` and `/nutrition/logged-foods`.
class DayRepository {
  final _api = locator<ApiClient>();

  /// The day for [date]; an unsaved empty day (id 0) if nothing is logged.
  Future<Day> getDay(DateTime date) async {
    final data = await _api.get('/nutrition/days/${apiDate(date)}');
    return Day.fromApi(data as Map<String, dynamic>);
  }

  /// Stored days from [from] to [to] (inclusive, at most 366 days), oldest
  /// first. Dates with nothing logged are left out.
  Future<List<Day>> getDays(DateTime from, DateTime to) async {
    final data = await _api.get(
      '/nutrition/days',
      query: {'from': apiDate(from), 'to': apiDate(to)},
    );
    return asJsonList(data).map(Day.fromApi).toList()
      ..sort((a, b) => a.dayTime.compareTo(b.dayTime));
  }

  /// The first [pageLimit] foods eaten in [mealCode] over the 5 days before
  /// [date], each with the amount last logged, or of the catalog (at 100 g)
  /// if there are none.
  Future<List<Food>> suggestFoods(DateTime date, MealCode mealCode) async {
    final data = await _api.get(
      '/nutrition/days/${apiDate(date)}/meals/${mealCode.value}/suggestions',
      query: pageQuery(1),
    );
    return Paged.fromApi(data, Food.fromSuggestionApi).items;
  }

  /// Logs [quantity] servings of [servingId] in [mealCode] on [date]. The
  /// backend creates the day on the first log.
  Future<Food> addLoggedFood(
    DateTime date,
    MealCode mealCode,
    int servingId,
    double quantity,
  ) async {
    final data = await _api.post(
      '/nutrition/days/${apiDate(date)}/meals/${mealCode.value}/logged-foods',
      {'servingId': servingId, 'quantity': quantity},
    );
    return Food.fromLoggedApi(data as Map<String, dynamic>);
  }

  Future<Food> updateLoggedFood(
    int loggedFoodId,
    int servingId,
    double quantity,
  ) async {
    final data = await _api.put('/nutrition/logged-foods/$loggedFoodId', {
      'servingId': servingId,
      'quantity': quantity,
    });
    return Food.fromLoggedApi(data as Map<String, dynamic>);
  }

  Future<void> deleteLoggedFood(int loggedFoodId) async {
    await _api.delete('/nutrition/logged-foods/$loggedFoodId');
  }
}

/// AI comments on days. They stay on the device (never sent to the backend),
/// keyed by the day's DATE_KEY.
class DayCommentsRepository {
  final _box = Hive.box<DayComments>(Collections.dayComments.value);

  DayComments? get(String dateKey) => _box.get(dateKey);

  Future<void> put(String dateKey, DayComments comments) async {
    await _box.put(dateKey, comments);
  }

  Future<void> clearAll() async {
    await _box.clear();
  }
}
