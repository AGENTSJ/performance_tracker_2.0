import 'dart:math';

import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';

/// A routine: either one of the user's custom routines (`/routines`) or the
/// session of one date (`/sessions/{date}`, [isCustom] false, [dateKey] set).
class Routine {
  /// Backend id; 0 for a date with no session yet.
  int id;
  String name;
  String desc;

  /// Workout ids in routine order.
  List<int> workoutsIds;

  /// The workouts themselves, in order, as last loaded.
  List<Workout> workouts;
  DateTime createdAt;
  bool isCustom;

  /// DATE_KEY (`yyyy-MM-dd`) of a session's date. Null for custom routines.
  String? dateKey;

  Routine({
    this.id = 0,
    required this.name,
    required this.workoutsIds,
    required this.createdAt,
    required this.isCustom,
    required this.desc,
    this.dateKey,
    List<Workout>? workouts,
  }) : workouts = workouts ?? [];

  /// A custom routine from `/routines`.
  factory Routine.fromApi(Map<String, dynamic> json) {
    final workouts = asJsonList(json['workouts']).map(Workout.fromApi).toList();
    return Routine(
      id: json['id'] as int,
      name: json['name'] as String,
      desc: json['description'] as String? ?? '',
      createdAt: parseApiTimestamp(json['createdAt'] as String),
      isCustom: true,
      workouts: workouts,
      workoutsIds: workouts.map((w) => w.id).toList(),
    );
  }

  /// A session from `/sessions/{date}`, named [name].
  factory Routine.fromSessionApi(Map<String, dynamic> json, String name) {
    final workouts = asJsonList(json['workouts']).map(Workout.fromApi).toList();
    final date = parseApiDate(json['dateKey'] as String);
    return Routine(
      id: json['id'] as int,
      name: name,
      desc: '',
      createdAt: date,
      isCustom: false,
      dateKey: apiDate(date),
      workouts: workouts,
      workoutsIds: workouts.map((w) => w.id).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'workoutsIds': workoutsIds,
    'createdAt': createdAt.toIso8601String(),
    'isCustom': isCustom,
    'desc': desc,
    'dateKey': dateKey,
  };
}

/// Narrows past sessions to a year, a month of that year, or one date. A
/// [day] needs a [month].
class SessionFilter {
  final int year;
  final int? month;
  final int? day;

  const SessionFilter({required this.year, this.month, this.day})
    : assert(day == null || month != null);

  /// Query parameters for `GET /sessions`.
  Map<String, String> toQuery() => {
    'year': '$year',
    if (month != null) 'month': '$month',
    if (day != null) 'day': '$day',
  };
}

/// A workout from the catalog: an app default ([userId] null, read-only) or
/// one of the user's custom workouts. [sets] are the user's sets of it,
/// loaded separately from `/sets`.
class Workout {
  /// Backend id; 0 for a workout not saved yet.
  int id;
  int? userId;
  String name;
  List<WorkSet> sets;
  String desc;
  String? imageUrl;
  List<WorkoutVolume> volumes;

  /// Percent drop (0 -> 100) in reps per equivalent set already done. Null
  /// uses [PERCENTAGE_DROP_PER_SET].
  double? percentDrop;

  /// The user's private note on this workout.
  String? note;

  /// How many of the user's sets of it are active (from the API).
  int activeSetCount;

  Workout({
    this.id = 0,
    this.userId,
    required this.name,
    required this.sets,
    required this.desc,
    required this.volumes,
    this.percentDrop,
    this.note,
    this.imageUrl,
    this.activeSetCount = 0,
  });

  bool get isStored => id != 0;

  /// App default workouts can't be edited or deleted.
  bool get isDefault => isStored && userId == null;

  factory Workout.fromApi(Map<String, dynamic> json) => Workout(
    id: json['id'] as int,
    userId: json['userId'] as int?,
    name: json['name'] as String,
    desc: json['description'] as String? ?? '',
    imageUrl: json['imageUrl'] as String?,
    volumes: asJsonList(json['volumes']).map(WorkoutVolume.fromApi).toList(),
    percentDrop: (json['percentageDrop'] as num?)?.toDouble(),
    note: json['note'] as String?,
    activeSetCount: json['activeSetCount'] as int? ?? 0,
    sets: [],
  );

  /// Body for `POST /workouts` and `PUT /workouts/{id}`. Volumes on the same
  /// muscle are merged; zero volumes and unknown muscles are dropped.
  Map<String, dynamic> toRequest() {
    final byCode = <String, double>{};
    for (final v in volumes) {
      final code = v.muscleCode;
      if (code == null || v.volume <= 0) continue;
      byCode[code] = (byCode[code] ?? 0) + v.volume;
    }
    return {
      'name': name.trim(),
      'description': desc,
      'imageUrl': imageUrl,
      'volumes': [
        for (final e in byCode.entries)
          {'muscleCode': e.key, 'volume': e.value > 100 ? 100.0 : e.value},
      ],
    };
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sets': sets.map((set) => set.toJson()).toList(),
    'desc': desc,
    'volumes': volumes.map((volume) => volume.toJson()).toList(),
    'percentDrop': percentDrop,
    'note': note,
  };

  // Returns reps that is assumed to be capable by user if previously no workout have been done
  double getFatigueAdjustedReps(double fatigue, int reps) {
    var sumOfAllVolumes = 0.0;
    for (final vol in volumes) {
      sumOfAllVolumes += vol.volume;
    }
    final percentageDrop = percentDrop ?? (PERCENTAGE_DROP_PER_SET);
    final numberOfEquivalentSetDone = (fatigue / sumOfAllVolumes).safe;
    var adjustedReps =
        (100 * reps) /
        (100 -
            exponentialSaturatedCurve(
              numberOfEquivalentSetDone,
              percentageDrop,
            ));
    return adjustedReps;
  }
}

// x = 100 * (1-e^-d * y)
// X is the percentage of performance lost , Y is the sets done , d is the  loss rate of performance meaning fatigue 1 get 15 % loss assumed
// 100 since performance cannot loose after 100 %. at 100 % u are dead.
// assumption that drop in performance is not linear given a fatigue level
double exponentialSaturatedCurve(double setsDone, double percentageDrop) {
  var d = findDecayRateForExponentialFunction(percentageDrop, 1);
  var dropPercentAfterSetsDone = 100 * (1 - exp(-1 * d * setsDone));
  return dropPercentAfterSetsDone;
}

double findDecayRateForExponentialFunction(double x, double y) {
  var d = -1 * log((x - 100).abs() / 100) * 1 / y;
  return d;
}

/// A user's set of a workout at [value] kg, tracked over time.
class WorkSet {
  /// Backend id; 0 for a set not saved yet.
  int id;
  int workoutId;
  double value;

  /// Logged reps, oldest first.
  List<TrackEntry> history;

  /// Most reps ever logged.
  int pr;

  /// Disabled sets keep their history but aren't trained.
  bool enabled;

  WorkSet({
    this.id = 0,
    this.workoutId = 0,
    required this.value,
    required this.history,
    required this.pr,
    required this.enabled,
  });

  factory WorkSet.fromApi(Map<String, dynamic> json) {
    final history = asJsonList(json['logs']).map(TrackEntry.fromApi).toList()
      ..sort((a, b) => a.entryDate.compareTo(b.entryDate));
    return WorkSet(
      id: json['id'] as int,
      workoutId: json['workoutId'] as int,
      value: toDouble(json['value']),
      enabled: json['isActive'] as bool? ?? true,
      pr: json['pr'] as int? ?? 0,
      history: history,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'value': value,
    'history': history.map((entry) => entry.toJson()).toList(),
    'pr': pr,
    'enabled': enabled,
  };
}

/// Reps logged on a set on one date (at most one per set per date).
class TrackEntry {
  /// Backend log id.
  int id;

  /// The logged date, with the time the log was saved, so entries of one
  /// day keep the order they were done in (fatigue depends on it).
  DateTime entryDate;
  int value;

  TrackEntry({this.id = 0, required this.entryDate, required this.value});

  factory TrackEntry.fromApi(Map<String, dynamic> json) {
    final date = parseApiDate(json['logDate'] as String);
    final saved = parseApiTimestamp(json['createdAt'] as String);
    return TrackEntry(
      id: json['id'] as int,
      entryDate: DateTime(
        date.year,
        date.month,
        date.day,
        saved.hour,
        saved.minute,
        saved.second,
        saved.millisecond,
        saved.microsecond,
      ),
      value: json['value'] as int,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'entryDate': entryDate.toIso8601String(),
    'value': value,
  };
}

/// How much one set of a workout trains a muscle. [muscleName] is the
/// display name ("Front Deltoid"); the backend code is [muscleCode].
class WorkoutVolume {
  String muscleName;
  double volume;
  WorkoutVolume({required this.muscleName, required this.volume});

  String? get muscleCode => Muscle.fromName(muscleName)?.code;

  factory WorkoutVolume.fromApi(Map<String, dynamic> json) {
    final code = json['muscleCode'] as String;
    return WorkoutVolume(
      muscleName: Muscle.fromCode(code)?.displayName ?? code,
      volume: toDouble(json['volume']),
    );
  }

  Map<String, dynamic> toJson() => {'muscleName': muscleName, 'volume': volume};
}
