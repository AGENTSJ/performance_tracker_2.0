import 'package:performance_tracker/core/api/api_client.dart';

enum Gender { male, female, other }

/// How active a user is day to day. Names match the backend values.
enum ActivityLevel {
  sedentary,
  lightlyActive,
  moderatelyActive,
  veryActive,
  extraActive,
}

/// The signed-in user: their account (`GET /user/me`) combined with their
/// active physical profile (height, weight, activity level).
class User {
  int id;
  String name;
  String email;
  Gender gender;
  DateTime? dateOfBirth;
  DateTime createdAt;

  /// cm.
  double height;

  /// kg.
  double weight;
  ActivityLevel? activityLevel;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.gender,
    required this.dateOfBirth,
    required this.createdAt,
    required this.height,
    required this.weight,
    required this.activityLevel,
  });

  /// Age in whole years today. Users created before date of birth was
  /// collected have none; 30 keeps the calorie maths reasonable for them.
  int get age => ageOn(DateTime.now());

  int ageOn(DateTime date) {
    final dob = dateOfBirth;
    if (dob == null) return 30;
    var age = date.year - dob.year;
    if (date.month < dob.month ||
        (date.month == dob.month && date.day < dob.day)) {
      age--;
    }
    return age;
  }

  /// [user] is the `/user/me` payload, [profile] the active physical
  /// profile (null when the user has none yet).
  factory User.fromApi(
    Map<String, dynamic> user,
    PhysicalProfile? profile,
  ) => User(
    id: user['id'] as int,
    name: user['name'] as String,
    email: user['email'] as String,
    gender: Gender.values.firstWhere(
      (g) => g.name == user['gender'],
      orElse: () => Gender.other,
    ),
    dateOfBirth: parseApiDateOrNull(user['dateOfBirth']),
    createdAt: parseApiTimestamp(user['createdAt'] as String),
    height: profile?.height ?? 170,
    weight: profile?.weight ?? 70,
    activityLevel: profile?.activityLevel,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'gender': gender.name,
    'dateOfBirth': dateOfBirth?.toIso8601String(),
    'age': age,
    'height': height,
    'weight': weight,
    'activityLevel': activityLevel?.name,
    'createdAt': createdAt.toIso8601String(),
  };
}

/// One entry in the user's body measurement history. Profiles are never
/// edited: a change adds a new one.
class PhysicalProfile {
  final int id;
  final double height;
  final double weight;
  final ActivityLevel activityLevel;
  final DateTime createdAt;

  PhysicalProfile({
    required this.id,
    required this.height,
    required this.weight,
    required this.activityLevel,
    required this.createdAt,
  });

  factory PhysicalProfile.fromApi(Map<String, dynamic> json) =>
      PhysicalProfile(
        id: json['id'] as int,
        height: toDouble(json['height']),
        weight: toDouble(json['weight']),
        activityLevel: ActivityLevel.values.firstWhere(
          (a) => a.name == json['activityLevel'],
          orElse: () => ActivityLevel.sedentary,
        ),
        createdAt: parseApiTimestamp(json['createdAt'] as String),
      );
}
