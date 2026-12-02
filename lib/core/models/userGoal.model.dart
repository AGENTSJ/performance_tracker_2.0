import 'package:performance_tracker/core/api/api_client.dart';

/// One entry in the user's goal history. Goals are never edited: saving goals
/// adds a new one, which becomes the active goal. A goal applies from the day
/// it was created until the next one.
class UserGoal {
  final int id;
  final int stepGoal;

  /// kg.
  final double targetWeight;

  /// Daily kcal deficit (cutting) or surplus (bulking); 0 is maintenance.
  final double caloricChangeGoal;
  final DateTime createdAt;

  UserGoal({
    required this.id,
    required this.stepGoal,
    required this.targetWeight,
    required this.caloricChangeGoal,
    required this.createdAt,
  });

  /// The local date the goal took effect.
  DateTime get startDate =>
      DateTime(createdAt.year, createdAt.month, createdAt.day);

  factory UserGoal.fromApi(Map<String, dynamic> json) => UserGoal(
    id: json['id'] as int,
    stepGoal: json['stepGoal'] as int,
    targetWeight: toDouble(json['targetWeight']),
    caloricChangeGoal: toDouble(json['calorieChangeGoal']),
    createdAt: parseApiTimestamp(json['createdAt'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'startDate': startDate.toIso8601String(),
    'stepGoal': stepGoal,
    'targetWeight': targetWeight,
    'caloricChangeGoal': caloricChangeGoal,
  };
}
