import 'package:hive/hive.dart';
import 'package:performance_tracker/core/models/activity.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';

part 'generated/day.model.g.dart';

@HiveType(typeId: 5)
class Day extends HiveObject {
  // HiveFields 0-3 and 5 were the fixed meals (`breakFast`, `lunch`,
  // `morningSnacks`, `dinner`, `eveningSnacks`). Meals now live only in
  // [meals]. Don't reuse those indexes.

  /// The day's meals, kept sorted by [Meal.order].
  @HiveField(6, defaultValue: [])
  late List<Meal> meals;

  @HiveField(7)
  DateTime dayTime;

  @HiveField(8)
  DayComments? comments;

  // HiveField 9 was `goalForToday` (removed in Phase 3: goals are periods in
  // the userGoals box). Don't reuse index 9.
  
  /// Legacy: no longer read or written. A day's routine is now found by its
  /// DATE_KEY in the routine box.
  @HiveField(10)
  int? routineId;
  
  @HiveField(11)
  Activity? activity;

  
  /// A new day gets one empty meal per [MealCode], in the day's order:
  /// breakfast, morning snacks, lunch, evening snacks, dinner.
  Day({required this.dayTime}) {
    meals = MealCode.values.map(Meal.empty).toList();
  }

  Map<String, dynamic> toJson() => {
    'meals': meals.map((meal) => meal.toJson()).toList(),
    'dayTime': dayTime.toIso8601String(),
    'comments': comments?.toJson(),
    'routineId': routineId,
    'activity': activity?.toJson(),
  };

  factory Day.fromJson(Map<String, dynamic> json) {
    Day day = Day(dayTime: DateTime.parse(json['dayTime'] as String));
    // Backups without a `meals` list keep each meal under its own key. Codes
    // and order are put right by MigrationService.migrateImportedData.
    final mealsJson = (json['meals'] as List<dynamic>?) ??
        ['breakFast', 'morningSnacks', 'lunch', 'eveningSnacks', 'dinner']
            .map((key) => json[key])
            .whereType<Map<String, dynamic>>()
            .toList();
    day.meals = mealsJson
        .map((mealJson) => Meal.fromJson(mealJson as Map<String, dynamic>))
        .toList();
    day.comments = json['comments'] != null 
        ? DayComments.fromJson(json['comments'] as Map<String, dynamic>)
        : null;
    day.routineId = json['routineId'] as int?;
    day.activity = json['activity'] != null
        ? Activity.fromJson(json['activity'] as Map<String, dynamic>)
        : null;
    return day;
  }
}

/// Which meal of the day a [Meal] is. Declared in the day's order, so a
/// code's index is its default [Meal.order].
@HiveType(typeId: 39)
enum MealCode {
  @HiveField(0)
  breakFast('BreakFast', 'Breakfast'),
  @HiveField(1)
  morningSnacks('MorningSnacks', 'Morning Snacks'),
  @HiveField(2)
  lunch('Lunch', 'Lunch'),
  @HiveField(3)
  eveningSnacks('EveningSnacks', 'Evening Snacks'),
  @HiveField(4)
  dinner('Dinner', 'Dinner');

  /// The code as stored in backups.
  final String value;
  final String displayName;
  const MealCode(this.value, this.displayName);

  static MealCode? fromValue(String? value) =>
      MealCode.values.where((code) => code.value == value).firstOrNull;
}

@HiveType(typeId: 6)
class Meal extends HiveObject {
  @HiveField(0)
  String mealName;

  @HiveField(1)
  List<Food> foods;

  @HiveField(2)
  double? calories;

  // Meals stored before codes existed read as breakfast at position 0 until
  // MigrationService sets the real values.
  @HiveField(3, defaultValue: MealCode.breakFast)
  MealCode mealCode;

  /// Position of the meal within its day, lowest first.
  @HiveField(4, defaultValue: 0)
  int order;

  Meal({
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

  Map<String, dynamic> toJson() => {
    'mealName': mealName,
    'mealCode': mealCode.value,
    'order': order,
    'foods': foods.map((food) => food.toJson()).toList(),
    'calories': calories,
  };

  factory Meal.fromJson(Map<String, dynamic> json) => Meal(
    mealName: json['mealName'] as String,
    foods: (json['foods'] as List<dynamic>)
        .map((foodJson) => Food.fromJson(foodJson as Map<String, dynamic>))
        .toList(),
    // Missing in older backups; MigrationService.migrateImportedData sets them.
    mealCode: MealCode.fromValue(json['mealCode'] as String?) ??
        MealCode.breakFast,
    order: json['order'] as int? ?? 0,
    calories: (json['calories'] as num?)?.toDouble(),
  );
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
