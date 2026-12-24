import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/core/repositories/userGoal.repository.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';
import 'package:performance_tracker/src/features/Dashboard/repositories/journey.repository.dart';

export 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart'
    show JourneyMode;

/// Goals (kept on the device, synced with the backend) and the calorie maths
/// built on them.
class UserGoalsService {

  var userService = locator<UserService>();
  final _goalRepo = locator<UserGoalRepository>();
  final _journeyRepo = locator<JourneyRepository>();

  /// Classifies a user's current goal as a cut, bulk or maintenance.
  /// Maintenance applies when the target weight is essentially the current
  /// weight, or when there is no caloric change goal set.
  JourneyMode getJourneyMode(User user, UserGoal goals) {
    final weightDiff = (goals.targetWeight - user.weight).abs();
    if (weightDiff <= MAINTENANCE_WEIGHT_TOLERANCE_KG ||
        goals.caloricChangeGoal == 0) {
      return JourneyMode.maintenance;
    }
    return goals.targetWeight < user.weight
        ? JourneyMode.cut
        : JourneyMode.bulk;
  }

  /// Signed deviation of [calories] from [maintenance] as a percentage.
  /// Negative means under maintenance, positive means over.
  double getMaintenanceDeviationPercent(double calories, double maintenance) {
    if (maintenance == 0) return 0;
    return ((calories - maintenance) / maintenance) * 100;
  }

  /// Whether [calories] is close enough to [maintenance] to count as a day
  /// "on track" while maintaining.
  bool isWithinMaintenance(double calories, double maintenance) {
    return getMaintenanceDeviationPercent(calories, maintenance).abs() <=
        MAINTENANCE_ADHERENCE_TOLERANCE_PERCENT;
  }
  Map<ActivityLevel,double> activityFactor = {
    ActivityLevel.sedentary : 1.2,
    ActivityLevel.lightlyActive : 1.375,
    ActivityLevel.moderatelyActive : 1.55,
    ActivityLevel.veryActive : 1.725,
    ActivityLevel.extraActive : 1.9,
  };

  int getDaysToReachWeightTarget(User user, UserGoal goal)
  {
    double weightDiff = (goal.targetWeight - user.weight).abs();
    var caloriesToChange = weightDiff*CALORIES_IN_1KG_FAT;

    var daysToReach = caloriesToChange/goal.caloricChangeGoal;
    return daysToReach.round();
  }

  /// Daily calorie target: maintenance minus the caloric change goal when
  /// losing weight, plus it when gaining.
  double getCalorieTarget(User user, UserGoal goal, double maintenance)
  {
    return user.weight >= goal.targetWeight
        ? maintenance - goal.caloricChangeGoal
        : maintenance + goal.caloricChangeGoal;
  }

  // ---------------------------------------------------------------------------
  // Goals
  // ---------------------------------------------------------------------------

  List<UserGoal>? _goals; // newest first
  UserGoal? _active;

  /// Fires with the active goal whenever it changes.
  final ValueNotifier<UserGoal?> activeGoalNotifier = ValueNotifier(null);

  /// The active goal. A user without one gets the recommended goals saved.
  Future<UserGoal> getActiveGoal({bool refresh = false}) async {
    if (!refresh && _active != null) return _active!;
    final active = await _goalRepo.getActiveGoal();
    if (active != null) {
      _setActive(active);
      return active;
    }
    return resetGoals();
  }

  /// Every goal, newest first.
  Future<List<UserGoal>> getAllGoals({bool refresh = false}) async {
    if (!refresh && _goals != null) return _goals!;
    _goals = await _goalRepo.getAllGoals();
    return _goals!;
  }

  /// The goal in effect on [date]: the latest one created by the end of
  /// that day, or null if there was none yet.
  Future<UserGoal?> getGoalForDate(DateTime date) async {
    return goalForDate(await getAllGoals(), date);
  }

  /// [getGoalForDate] over an already loaded list (newest first or not).
  UserGoal? goalForDate(List<UserGoal> goals, DateTime date) {
    final day = _dateOnly(date);
    UserGoal? best;
    for (final goal in goals) {
      if (goal.startDate.isAfter(day)) continue;
      if (best == null || goal.createdAt.isAfter(best.createdAt)) best = goal;
    }
    return best;
  }

  /// Goals can't be changed while a journey is ongoing: the journey is
  /// measured against the goal it started with.
  Future<bool> isGoalLocked() async =>
      await _journeyRepo.getActiveJourney() != null;

  /// Saves new goal values as the active goal (earlier goals stay as
  /// history). Throws an ApiException (conflict) while a journey is ongoing.
  Future<UserGoal> saveGoal({
    required int stepGoal,
    required double targetWeight,
    required double caloricChangeGoal,
  }) async {
    final goal = await _goalRepo.addGoal(
      stepGoal: stepGoal,
      targetWeight: targetWeight,
      caloricChangeGoal: caloricChangeGoal,
    );
    _goals = null;
    _setActive(goal);
    return goal;
  }

  /// Forgets cached goals (on sign-out).
  void invalidate() {
    _goals = null;
    _active = null;
    activeGoalNotifier.value = null;
  }

  void _setActive(UserGoal goal) {
    _active = goal;
    activeGoalNotifier.value = goal;
  }

  DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  ActivityLevel getActivity(int steps) {
      if (steps<= 3500)
      {
        return ActivityLevel.sedentary;
      }
      if (steps<= 10000)
      {
        return ActivityLevel.lightlyActive;
      }
      if(steps<= 14000)
      {
        return ActivityLevel.moderatelyActive;
      }
      if(steps<=20000)
      {
        return ActivityLevel.veryActive;
      }
      if(steps > 20000)
      {
        return ActivityLevel.extraActive;
      }
      return ActivityLevel.sedentary;
  }

  /// Saves the recommended goals (from the user's height and weight) as the
  /// active goal.
  Future<UserGoal> resetGoals() async
  {
    var user = await userService.getUserData();
    var recommendedUserWeight = getRecommendedWeight(user);
    double caloricChangeGoal;
    if ((recommendedUserWeight - user.weight).abs() <=
        MAINTENANCE_WEIGHT_TOLERANCE_KG) // GOOD WEIGHT -> MAINTAIN
    {
      caloricChangeGoal = 0;
    } else if (recommendedUserWeight < user.weight) // SHOULD CUT
    {
      caloricChangeGoal = CALORIE_DEFICIT_LIMIT;
    } else // SHOULD BULK
    {
      caloricChangeGoal = CAL_SURPLUS_LIMIT;
    }
    return saveGoal(
      stepGoal: STANDARD_STEP_LIMIT,
      targetWeight: recommendedUserWeight.round().toDouble(),
      caloricChangeGoal: caloricChangeGoal,
    );
  }
  
  double fetchMaintenanceCalories(User user , MacroNutrients macro,{int steps= 3500})
  {
    var bmr = _getBmr(user);
    var calories = 0.0;
    var neat = 150;
    var tde = _getThermicEffectOfFood(macro);
    const MET = 3;
    if(steps<3500)
    {
      steps = 3500;
    }
    var moveMin = _getMoveMin(steps);
    calories = bmr+neat+tde+(moveMin.inMinutes*MET);
    return calories;
  }

  double _getThermicEffectOfFood(MacroNutrients macro)
  {
    var calBurnInProteins = macro.protein*1.2;
    var calBurnInCarb = macro.protein*0.4;
    var calBurnInFat = macro.protein*0.27;
    return calBurnInFat+calBurnInCarb+calBurnInProteins;
  }
  double getBMI(User user)
  {
    
    double heightInMeters = user.height / 100;
    return user.weight / (heightInMeters * heightInMeters);
  }

  double getRecommendedWeight(User user)
  {
    var hInMeter = (user.height)/100; 
    return hInMeter*hInMeter*RECOMMENDED_B_M_I;
  }

  double _getBmr(User user)
  {
    switch (user.gender)
    {
      case Gender.male:
        return (10*user.weight)+(6.25*user.height) - (5 * user.age)+5;
      case Gender.female:
        return (10*user.weight)+(6.25*user.height) - (5 * user.age) -161;
      default:
        return (10*user.weight)+(6.25*user.height) - (5 * user.age) -161;
    }
  }
  Duration _getMoveMin(int steps) {
    const secondToTakeAStep = 0.5;
    var totalSeconds = (steps * secondToTakeAStep).round();
    return Duration(seconds: totalSeconds);
  }
}