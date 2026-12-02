import 'package:hive/hive.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/activity.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';

part 'generated/day.model.g.dart';

/// One date of the user's food log, from `GET /nutrition/days/{date}`.
///
/// [id] is 0 for a date nothing has been logged on yet; the backend creates
/// the day when the first food is logged. [comments] (AI feedback) are kept on
/// the device and [activity] comes from the activity API; both are attached
/// by DayService.
class Day {
  int id;
  DateTime dayTime;

  /// The day's meals, sorted by [Meal.order].
  List<Meal> meals;

  DayComments? comments;
  Activity? activity;

  /// A day with one empty meal per [MealCode], in the day's order.
  Day({required this.dayTime, this.id = 0, List<Meal>? meals})
    : meals = meals ?? MealCode.values.map(Meal.empty).toList();

  bool get isStored => id != 0;

  factory Day.fromApi(Map<String, dynamic> json) {
    final meals = asJsonList(json['meals']).map(Meal.fromApi).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return Day(
      id: json['id'] as int,
      dayTime: parseApiDate(json['dateTime'] as String),
      meals: meals,
    );
  }
}

/// Which meal of the day a [Meal] is. Declared in the day's order, so a
/// code's index is its default [Meal.order].
enum MealCode {
  breakFast('BreakFast', 'Breakfast'),
  morningSnacks('MorningSnacks', 'Morning Snacks'),
  lunch('Lunch', 'Lunch'),
  eveningSnacks('EveningSnacks', 'Evening Snacks'),
  dinner('Dinner', 'Dinner');

  /// The code the backend uses.
  final String value;
  final String displayName;
  const MealCode(this.value, this.displayName);

  static MealCode? fromValue(String? value) =>
      MealCode.values.where((code) => code.value == value).firstOrNull;
}

class Meal {
  /// Backend id; 0 until the day is stored.
  int id;
  String mealName;

  /// The foods logged in this meal (see [Food.loggedFoodId]).
  List<Food> foods;
  double? calories;
  MealCode mealCode;

  /// Position of the meal within its day, lowest first.
  int order;

  Meal({
    this.id = 0,
    required this.mealName,
    required this.foods,
    required this.mealCode,
    required this.order,
    this.calories,
  });

  /// An empty meal for [code], at the code's default position.
  factory Meal.empty(MealCode code) => Meal(
    mealName: code.displayName,
    foods: [],
    mealCode: code,
    order: code.index,
  );

  factory Meal.fromApi(Map<String, dynamic> json) {
    final code = MealCode.fromValue(json['mealCode'] as String?) ??
        MealCode.breakFast;
    return Meal(
      id: json['id'] as int,
      mealName: code.displayName,
      mealCode: code,
      order: json['order'] as int? ?? code.index,
      calories: toDouble(json['calories']),
      foods: asJsonList(json['loggedFoods']).map(Food.fromLoggedApi).toList(),
    );
  }
}

enum Weekday {
  Monday,
  Tuesday,
  Wednesday,
  Thursday,
  Friday,
  Saturday,
  Sunday,
}

enum Months {
  January,
  February,
  March,
  April,
  May,
  June,
  July,
  August,
  September,
  October,
  November,
  December,
}

/// AI feedback on a day's diet. Stays on the device (Hive), keyed by the
/// day's DATE_KEY; it is never sent to the backend.
@HiveType(typeId: 7)
class DayComments extends HiveObject {
  @HiveField(0)
  GeneratedComment? macroNutrientsComments;

  @HiveField(1)
  GeneratedComment? microNutrientsComments;

  @HiveField(2)
  GeneratedComment? overallDietComments;

  DayComments({
    this.macroNutrientsComments,
    this.microNutrientsComments,
    this.overallDietComments,
  });

  Map<String, dynamic> toJson() => {
    'macroNutrientsComments': macroNutrientsComments?.toJson(),
    'microNutrientsComments': microNutrientsComments?.toJson(),
    'overallDietComments': overallDietComments?.toJson(),
  };

  factory DayComments.fromJson(Map<String, dynamic> json) => DayComments(
    macroNutrientsComments: json['macroNutrientsComments'] != null
        ? GeneratedComment.fromJson(json['macroNutrientsComments'] as Map<String, dynamic>)
        : null,
    microNutrientsComments: json['microNutrientsComments'] != null
        ? GeneratedComment.fromJson(json['microNutrientsComments'] as Map<String, dynamic>)
        : null,
    overallDietComments: json['overallDietComments'] != null
        ? GeneratedComment.fromJson(json['overallDietComments'] as Map<String, dynamic>)
        : null,
  );
}

@HiveType(typeId: 8)
class GeneratedComment extends HiveObject {
  @HiveField(0)
  String comment;

  @HiveField(1)
  DateTime timeOfGeneration;

  @HiveField(2)
  MacroNutrients macrosAtGenTime;

  GeneratedComment({
    required this.comment,
    required this.timeOfGeneration,
    required this.macrosAtGenTime,
  });

  Map<String, dynamic> toJson() => {
    'comment': comment,
    'timeOfGeneration': timeOfGeneration.toIso8601String(),
    'macrosAtGenTime': macrosAtGenTime.toJson(),
  };

  factory GeneratedComment.fromJson(Map<String, dynamic> json) => GeneratedComment(
    comment: json['comment'] as String,
    timeOfGeneration: DateTime.parse(json['timeOfGeneration'] as String),
    macrosAtGenTime: MacroNutrients.fromJson(json['macrosAtGenTime'] as Map<String, dynamic>),
  );
}
