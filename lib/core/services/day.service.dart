import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/activity.model.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/repositories/activity.repository.dart';
import 'package:performance_tracker/core/repositories/day.repository.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/features/Nutrition/services/foods.service.dart';

/// The food log with each day's AI comments and steps attached. All of it is
/// on the device; the food log and steps sync with the backend.
class DayService {
  final _dayRepo = locator<DayRepository>();
  final _commentsRepo = locator<DayCommentsRepository>();
  final _activityRepo = locator<ActivityRepository>();
  final goalService = locator<UserGoalsService>();
  final _commonService = locator<CommonService>();

  /// Incremented after every logged-food change, so screens showing day
  /// totals (dashboard, charts) can reload.
  final ValueNotifier<int> changes = ValueNotifier(0);

  /// The day for [date], with comments and steps. A date with nothing logged
  /// is an unsaved empty day (id 0) with its five empty meals.
  Future<Day> getDayDataByDate(DateTime date) async {
    final results = await Future.wait([
      _dayRepo.getDay(date),
      _activityRepo.getSteps(date, date),
    ]);
    final day = results[0] as Day;
    final steps = results[1] as Map<String, int>;
    _attach(day, steps);
    return day;
  }

  /// Days with food logged from [from] to [to] (inclusive, at most 366
  /// days), oldest first, with comments and steps. Pass [includeEmpty] to
  /// also get an empty day for every date with nothing logged.
  Future<List<Day>> getDaysInRange(
    DateTime from,
    DateTime to, {
    bool includeEmpty = false,
  }) async {
    final results = await Future.wait([
      _dayRepo.getDays(from, to),
      _activityRepo.getSteps(from, to),
    ]);
    var days = results[0] as List<Day>;
    final steps = results[1] as Map<String, int>;
    if (includeEmpty) {
      final byKey = {for (final d in days) _commonService.getDateKey(d.dayTime): d};
      days = [];
      for (
        var date = DateTime(from.year, from.month, from.day);
        !date.isAfter(to);
        date = DateTime(date.year, date.month, date.day + 1)
      ) {
        days.add(byKey[_commonService.getDateKey(date)] ?? Day(dayTime: date));
      }
    }
    for (final day in days) {
      _attach(day, steps);
    }
    return days;
  }

  void _attach(Day day, Map<String, int> steps) {
    final key = _commonService.getDateKey(day.dayTime);
    day.comments = _commentsRepo.get(key);
    day.activity = Activity(steps: steps[key] ?? 0);
  }

  /// Logs [food] (its [Food.quantity] grams) in [meal] of [day], adds the
  /// logged entry to the meal and returns it. [food] must be a catalog food
  /// (saved, with a grams serving); a server search result is copied to the
  /// device first.
  Future<Food> logFood(Day day, Meal meal, Food food) async {
    food = await locator<FoodService>().ensureLocal(food);
    final servingId = food.gramsServingId;
    if (food.id == null || servingId == null) {
      throw ApiException(
        code: ApiException.badResponse,
        message: 'Save "${food.name}" to your foods before logging it',
      );
    }
    final logged = await _dayRepo.addLoggedFood(
      day.dayTime,
      meal.mealCode,
      servingId,
      food.quantity.value,
    );
    meal.foods.add(logged);
    day.id = day.id == 0 ? -1 : day.id; // stored now; real id on next load
    _recalculate(meal);
    changes.value++;
    return logged;
  }

  /// Saves a logged food's new quantity ([Food.quantity] grams).
  Future<void> updateLoggedFood(Meal meal, Food food) async {
    final id = food.loggedFoodId;
    final servingId = food.gramsServingId;
    if (id == null || servingId == null) return;
    final updated = await _dayRepo.updateLoggedFood(
      id,
      servingId,
      food.quantity.value,
    );
    final index = meal.foods.indexOf(food);
    if (index >= 0) meal.foods[index] = updated;
    _recalculate(meal);
    changes.value++;
  }

  /// Removes a logged food from [meal].
  Future<void> removeLoggedFood(Meal meal, Food food) async {
    final id = food.loggedFoodId;
    if (id != null) await _dayRepo.deleteLoggedFood(id);
    meal.foods.remove(food);
    _recalculate(meal);
    changes.value++;
  }

  void _recalculate(Meal meal) {
    meal.calories = meal.foods.fold<double>(0, (sum, f) => sum + f.macros.calories);
  }

  /// Saves [day]'s AI comments on the device.
  Future<void> saveDayComments(Day day) async {
    final comments = day.comments;
    if (comments == null) return;
    await _commentsRepo.put(_commonService.getDateKey(day.dayTime), comments);
  }

  /// Maintenance calories for [day], from [user], the day's food and the
  /// steps on the day.
  double getMaintenanceCalories(Day day, User user) {
    return goalService.fetchMaintenanceCalories(
      user,
      getDaysCalories(day),
      steps: day.activity?.steps ?? 0,
    );
  }

  bool hasFood(Day day) {
    return day.meals.any((meal) => meal.foods.isNotEmpty);
  }

  String getDateString(DateTime date) {
    var year = date.year;
    var month = date.month;
    var dayOfMonth = date.day;
    return "$dayOfMonth ${Months.values[month - 1].name.substring(0, 3)} $year";
  }

  MacroNutrients getDaysCalories(Day day) {
    var total = 0.0;
    var protein = 0.0;
    var fats = 0.0;
    var carbs = 0.0;
    var fiber = 0.0;
    for (var meal in day.meals) {
      for (var food in meal.foods) {
        total += food.macros.calories;
        protein += food.macros.protein;
        fats += food.macros.fat;
        carbs += food.macros.carbohydrate;
        fiber += food.macros.fiber;
      }
    }
    return MacroNutrients(protein, carbs, fats, fiber, total);
  }
}
