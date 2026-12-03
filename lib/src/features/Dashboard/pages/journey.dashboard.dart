import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/health.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/calorie.chart.dart';
import 'package:performance_tracker/src/features/Journal/widgets/journal.lock.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/journey.graph.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/steps.chart.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/journey.component.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({Key? key}) : super(key: key);

  @override
  _ActivityPageState createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  int steps = 0;
  double? maintenance;
  var moveKm = 0.0;
  Day? day;
  User? user;
  Journey? currentJourney;
  var healthService = locator<HealthService>();
  var commonService = locator<CommonService>();
  var userGoalsService = locator<UserGoalsService>();
  var userService = locator<UserService>();
  var dayService = locator<DayService>();
  var journeyService = locator<JourneyService>();
  bool isLoading = true;
  UserGoal? userGoals;
  ScrollController daysScrollController = ScrollController();
  var smallLabelHeadingDecor = TextStyle(
    color: TEXT_SECONDARY,
    fontWeight: FontWeight.w500,
    fontSize: 12.sp,
  );
  var smallLabelDecor = TextStyle(
    color: TEXT_PRIMARY,
    fontWeight: FontWeight.w500,
    fontSize: 15.sp,
  );
  MacroNutrients? nutrientsForToday;
  Object? loadError;

  /// Bumped on every reload so the journey card refreshes its progress too.
  int refreshToken = 0;
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    setUpUi(DateTime.now());
    // Other tabs log food, edit the profile or goals; reload when they do.
    dayService.changes.addListener(_onDataChanged);
    userService.userNotifier.addListener(_onUserChanged);
    userGoalsService.activeGoalNotifier.addListener(_onGoalChanged);
  }

  @override
  void dispose() {
    dayService.changes.removeListener(_onDataChanged);
    userService.userNotifier.removeListener(_onUserChanged);
    userGoalsService.activeGoalNotifier.removeListener(_onGoalChanged);
    daysScrollController.dispose();
    super.dispose();
  }

  void _onDataChanged() => setUpUi(DateTime.now());

  // The first load fills these caches itself, which fires the notifiers;
  // only later changes need a reload.
  void _onUserChanged() {
    if (isLoading) return;
    final changed = userService.userNotifier.value;
    if (changed != null && !identical(changed, user)) setUpUi(DateTime.now());
  }

  void _onGoalChanged() {
    if (isLoading) return;
    final changed = userGoalsService.activeGoalNotifier.value;
    if (changed != null && !identical(changed, userGoals)) {
      setUpUi(DateTime.now());
    }
  }

  /// Loads today's stats. The first load shows a spinner (or an error with
  /// retry); later reloads keep the current numbers on screen and show a
  /// toast if they fail.
  Future<void> setUpUi(DateTime date) async {
    final seq = ++_loadSeq;
    try {
      final results = await Future.wait([
        userGoalsService.getActiveGoal(),
        userService.getUserData(),
        dayService.getDayDataByDate(date),
        healthService.getStepsByDate(date),
        journeyService.getActiveJourney(),
      ]);
      if (seq != _loadSeq) return; // a newer load is running
      userGoals = results[0] as UserGoal;
      user = results[1] as User;
      day = results[2] as Day;
      currentJourney = results[4] as Journey?;
      // The device's count is fresher than the last synced one.
      final deviceSteps = results[3] as int;
      steps = deviceSteps > 0 ? deviceSteps : (day!.activity?.steps ?? 0);
      day!.activity!.steps = steps;
      moveKm = (steps * 0.762).round() / 1000;
      nutrientsForToday = dayService.getDaysCalories(day!);
      maintenance = userGoalsService.fetchMaintenanceCalories(
        user!,
        steps: steps,
        nutrientsForToday!,
      );
      loadError = null;
      refreshToken++;
    } catch (e) {
      if (seq != _loadSeq) return;
      if (isLoading || day == null) {
        loadError = e;
      } else {
        showErrorToast(e);
      }
    }
    if (isLoading) {
      await Future.delayed(Duration(milliseconds: WAITING_PERIOD_PAGE_SWITCH_MS));
    }
    isLoading = false;
    refreshState();
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BACKGROUND,
      appBar: AppBar(
        foregroundColor: TEXT_PRIMARY,
        title: day == null
            ? null
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    commonService.getDateString(day!.dayTime),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: TEXT_SECONDARY,
                      fontSize: 17.sp,
                    ),
                  ),
                ],
              ),
        backgroundColor: BACKGROUND,
        scrolledUnderElevation: 0,
      ),
      body: isLoading
          ? LoadingPage()
          : loadError != null
          ? ErrorRetryView(
              error: loadError!,
              onRetry: () {
                setState(() => isLoading = true);
                setUpUi(DateTime.now());
              },
            )
          : RefreshIndicator(
              onRefresh: () async {
                await setUpUi(DateTime.now());
              },
              child: SingleChildScrollView(
                physics: AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14.0.r),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 10.h),
                      // journey
                      JourneyComponent(
                        refreshToken: refreshToken,
                        onChange: (journey) {
                          // Started, stopped or completed: the graph below
                          // follows the journey shown in the card.
                          setState(() => currentJourney = journey);
                        },
                      ),
                      SizedBox(height: 20.h),
                      // current day stats
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8.r),
                          color: SURFACE2,
                        ),
                        child: Column(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: BORDER_SECONDARY),
                                ),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Row(
                                children: [
                                  Padding(
                                    padding: EdgeInsets.all(14.0.r),
                                    child: Text(
                                      "Todays Stats",
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        fontSize: 16.sp,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: BORDER_SECONDARY),
                                ),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 180.h,
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 20.0.r,
                                        ),
                                        child: StepsChart(
                                          key: ValueKey(steps),
                                          totalCount: userGoals!.stepGoal
                                              .toDouble(),
                                          count: steps.toDouble(),
                                          centerSpace: 50,
                                          lineRadius: 20,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: SizedBox(
                                      height: 150.h,
                                      child: CalorieChart(
                                        key: ValueKey(
                                          '${nutrientsForToday?.calories}-$maintenance',
                                        ),
                                        day: day!,
                                        user: user!,
                                        centerSpace: 50,
                                        lineRadius: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: BORDER_SECONDARY),
                                ),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 8.0.h),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            "${userGoals!.stepGoal}",
                                            style: smallLabelDecor,
                                          ),
                                          SizedBox(height: 5.h),
                                          Text(
                                            "Step Goal",
                                            style: smallLabelHeadingDecor,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            moveKm.toStringAsFixed(2),
                                            style: smallLabelDecor,
                                          ),
                                          SizedBox(height: 5.h),
                                          Text(
                                            "Km Traveled",
                                            style: smallLabelHeadingDecor,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            "${userGoalsService.getCalorieTarget(user!, userGoals!, maintenance!).safe.round()}",
                                            style: smallLabelDecor,
                                          ),
                                          SizedBox(height: 5.h),
                                          Text(
                                            "Calorie Goal",
                                            style: smallLabelHeadingDecor,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            "${(maintenance!).safe.round()}",
                                            style: smallLabelDecor,
                                          ),
                                          SizedBox(height: 5.h),
                                          Text(
                                            "Maintenance",
                                            style: smallLabelHeadingDecor,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20.h),
                      // journey tracker
                      if (currentJourney != null &&
                          (currentJourney!.status == JourneyStatus.onProgress ||
                              currentJourney!.status ==
                                  JourneyStatus.completed))
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8.r),
                            color: SURFACE2,
                          ),
                          child: Column(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: BORDER_SECONDARY),
                                  ),
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(14.0.r),
                                  child: Row(
                                    children: [
                                      Text(
                                        "Journey Timeline",
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 16.sp,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.all(14.0.r),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: JourneyGraph(
                                    key: ValueKey(
                                      '${currentJourney!.id}-$refreshToken',
                                    ),
                                    journey: currentJourney!,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      SizedBox(height: 20.h),
                      // journal
                      JournalLock(),
                      SizedBox(height: 20.h),

                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
