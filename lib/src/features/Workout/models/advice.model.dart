import 'package:performance_tracker/core/api/api_client.dart';

/// The area of life an advice is about. [code] is the backend value.
enum AdviceCategory {
  nutrition('NUTRITION', 'Nutrition'),
  hydration('HYDRATION', 'Hydration'),
  training('TRAINING', 'Training'),
  recoverySleep('RECOVERY_SLEEP', 'Recovery & Sleep'),
  weightManagement('WEIGHT_MANAGEMENT', 'Weight Management'),
  healthWellness('HEALTH_WELLNESS', 'Health & Wellness'),
  activity('ACTIVITY', 'Activity'),
  mentalWellness('MENTAL_WELLNESS', 'Mental Wellness'),
  habits('HABITS', 'Habits'),
  supplements('SUPPLEMENTS', 'Supplements'),
  performance('PERFORMANCE', 'Performance');

  final String code;
  final String displayName;
  const AdviceCategory(this.code, this.displayName);

  static AdviceCategory fromCode(String? code) => AdviceCategory.values
      .firstWhere((c) => c.code == code, orElse: () => AdviceCategory.training);
}

/// Whether following an advice worked. Names match the backend values.
enum AdviceStatus { worked, onGoing, notWorked }

/// A piece of coaching advice: what to do ([adviceDesc]), when it applies
/// ([conditions]) and whether it worked ([status]).
class Advice {
  /// Backend id; 0 for an advice not saved yet.
  int id;
  String adviceDesc;
  String conditions;
  String title;
  AdviceCategory category;
  AdviceStatus status;

  /// When it was added.
  DateTime? date;

  Advice({
    this.id = 0,
    required this.adviceDesc,
    required this.conditions,
    required this.title,
    required this.date,
    this.category = AdviceCategory.training,
    this.status = AdviceStatus.onGoing,
  });

  factory Advice.fromApi(Map<String, dynamic> json) => Advice(
    id: json['id'] as int,
    title: json['title'] as String,
    adviceDesc: json['description'] as String,
    conditions: json['conditions'] as String,
    category: AdviceCategory.fromCode(json['category'] as String?),
    status: AdviceStatus.values.firstWhere(
      (s) => s.name == json['status'],
      orElse: () => AdviceStatus.onGoing,
    ),
    date: parseApiTimestamp(json['createdAt'] as String),
  );

  /// Body for `POST /advices`.
  Map<String, dynamic> toCreateRequest() => {
    'title': title.trim(),
    'description': adviceDesc.trim(),
    'conditions': conditions.trim(),
    'category': category.code,
    'status': status.name,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'adviceDesc': adviceDesc,
    'conditions': conditions,
    'title': title,
    'category': category.code,
    'status': status.name,
    'date': date?.toIso8601String(),
  };
}

/// The user's advices with one [type] (status), grouped for display. Built
/// by AdviceService from the flat advice list; not stored.
class AdviceSet {
  DateTime? lastUpdated;
  String title;
  List<Advice> advices;
  AdviceStatus type;

  AdviceSet({
    required this.lastUpdated,
    required this.title,
    required this.advices,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
    'lastUpdated': lastUpdated?.toIso8601String(),
    'title': title,
    'advices': advices.map((advice) => advice.toJson()).toList(),
    'type': type.name,
  };
}
