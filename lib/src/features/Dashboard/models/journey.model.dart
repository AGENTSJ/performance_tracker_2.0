import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';

enum JourneyStatus {
  onProgress('OnGoing'),
  failed('Failed'),
  completed('Succeeded');

  /// The backend's journeyState value.
  final String apiValue;
  const JourneyStatus(this.apiValue);

  static JourneyStatus fromApi(String? value) => JourneyStatus.values
      .firstWhere((s) => s.apiValue == value, orElse: () => onProgress);
}

/// How a journey is measured: a cut or bulk accumulates calorie change
/// towards the goal weight; maintenance counts days eaten near maintenance.
enum JourneyMode { cut, bulk, maintenance }

/// A journey's progress, computed by the backend from the days logged
/// between its start and end.
class JourneyProgress {
  /// Null only when no start weight is known.
  final JourneyMode? mode;

  /// Days with at least one food logged.
  final int loggedDays;

  /// Summed daily deficit (cut) or surplus (bulk) against maintenance. Null
  /// when maintenance can't be computed (no date of birth or profile).
  final double? caloriesChangeAchieved;
  final int stepsWalked;

  /// Logged days within the maintenance tolerance. Null like
  /// [caloriesChangeAchieved].
  final int? adheredDays;

  const JourneyProgress({
    this.mode,
    this.loggedDays = 0,
    this.caloriesChangeAchieved,
    this.stepsWalked = 0,
    this.adheredDays,
  });

  factory JourneyProgress.fromApi(Map<String, dynamic>? json) {
    if (json == null) return const JourneyProgress();
    return JourneyProgress(
      mode: JourneyMode.values.where((m) => m.name == json['mode']).firstOrNull,
      loggedDays: json['loggedDays'] as int? ?? 0,
      caloriesChangeAchieved: (json['caloriesChangeAchieved'] as num?)
          ?.toDouble(),
      stepsWalked: json['stepsWalked'] as int? ?? 0,
      adheredDays: json['adheredDays'] as int?,
    );
  }
}

/// A period in which the user works towards [goal]. Progress is computed by
/// the backend on every read.
class Journey {
  final int id;
  final DateTime startDate;

  /// Last day; null while the journey is ongoing.
  final DateTime? tillDate;
  final JourneyStatus status;

  /// Set when the journey was stopped (failed).
  final String? reasonToStop;
  final UserGoal goal;

  /// The user's physical profile on [startDate], if they had one then.
  final PhysicalProfile? startProfile;
  final JourneyProgress progress;

  Journey({
    required this.id,
    required this.startDate,
    required this.tillDate,
    required this.status,
    required this.reasonToStop,
    required this.goal,
    required this.startProfile,
    required this.progress,
  });

  double get caloriesChangeAchieved => progress.caloriesChangeAchieved ?? 0;
  int get stepsWalked => progress.stepsWalked;

  /// The weight the journey started at, if known.
  double? get startWeight => startProfile?.weight;

  factory Journey.fromApi(Map<String, dynamic> json) => Journey(
    id: json['id'] as int,
    startDate: parseApiDate(json['startDate'] as String),
    tillDate: parseApiDateOrNull(json['tillDate']),
    status: JourneyStatus.fromApi(json['journeyState'] as String?),
    reasonToStop: json['stoppingReason'] as String?,
    goal: UserGoal.fromApi(json['goal'] as Map<String, dynamic>),
    startProfile: json['startPhysicalProfile'] == null
        ? null
        : PhysicalProfile.fromApi(
            json['startPhysicalProfile'] as Map<String, dynamic>,
          ),
    progress: JourneyProgress.fromApi(json['progress'] as Map<String, dynamic>?),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'startDate': startDate.toIso8601String(),
    'tillDate': tillDate?.toIso8601String(),
    'status': status.name,
    'reasonToStop': reasonToStop,
    'goal': goal.toJson(),
    'startWeight': startWeight,
    'caloriesChangeAchieved': progress.caloriesChangeAchieved,
    'stepsWalked': progress.stepsWalked,
    'loggedDays': progress.loggedDays,
    'adheredDays': progress.adheredDays,
    'mode': progress.mode?.name,
  };
}
