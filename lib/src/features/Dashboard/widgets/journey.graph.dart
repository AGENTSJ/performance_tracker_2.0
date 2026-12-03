import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';

class JourneyGraph extends StatefulWidget {
  final Journey journey;
  const JourneyGraph({super.key, required this.journey});

  @override
  State<JourneyGraph> createState() => _JourneyGraphState();
}

class _JourneyGraphState extends State<JourneyGraph> {
  final List<BarChartGroupData> barGroups = [];

  final dayService = locator<DayService>();
  final userService = locator<UserService>();
  final commonService = locator<CommonService>();
  final goalService = locator<UserGoalsService>();
  final journeyService = locator<JourneyService>();
  UserGoal? goal;
  double clampPercent(double value) => value.clamp(-100, 100).round().toDouble();
  User? user;
  List<Day> days = [];
  List<_DataRepresentation> barMetaData = [];
  double graphWidth = 50;
  double widthPerPoint = 70;
  double maxY = 0;
  JourneyMode mode = JourneyMode.cut;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _setUpUi();
  }

  Future<void> _setUpUi() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      user = await userService.getUserData();
      // The journey's mode is fixed by the user's goal when it started.
      // Every calculation uses the goal the journey was started with.
      goal = journeyService.getJourneyGoal(widget.journey);
      mode = goalService.getJourneyMode(widget.journey.userAtStart, goal!);
      await _setUpGraphData();
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }
  _DataRepresentation _getCaloriesAndStepDataByLog(Day day , JourneyLog log)
  {
    final calories = dayService.getDaysCalories(day);
    // Maintenance for that day, using the user as logged on that day.
    final maintenance = dayService.getMaintenanceCalories(day, log.userAtDay);
    final changeGoal = goal!.caloricChangeGoal == 0 ? 1 : goal!.caloricChangeGoal;
    double calorieChange = 0;
    double calorieChangePercentage;
    switch (mode) {
      case JourneyMode.cut:
        calorieChange = maintenance - calories.calories;
        calorieChangePercentage = (calorieChange / changeGoal)*100;
        break;
      case JourneyMode.bulk:
        calorieChange = calories.calories - maintenance;
        calorieChangePercentage = (calorieChange / changeGoal)*100;
        break;
      case JourneyMode.maintenance:
        // Closer to 0 is better: how far the day strayed from maintenance.
        calorieChange = calories.calories - maintenance;
        calorieChangePercentage = goalService.getMaintenanceDeviationPercent(
            calories.calories, maintenance);
        break;
    }

    final stepGoal = goal!.stepGoal == 0 ? 1 : goal!.stepGoal;
    var stepChangeGoalPerentage = ((day.activity?.steps ?? 0) / stepGoal)*100;
    return _DataRepresentation(calorieGraphValue: clampPercent(calorieChangePercentage), stepGraphValue: clampPercent(stepChangeGoalPerentage), caloriePercentage: calorieChangePercentage.round().toDouble(), stepsPercentage: stepChangeGoalPerentage.round().toDouble(),calorieChange: calorieChange.round().toDouble());
  }
  Future<void> _setUpGraphData() async {
    final count = widget.journey.logs.length;
    days = [];
    barGroups.clear();
    barMetaData = [];
    maxY = 0;
    
    for (int i = 0; i < count; i++) {
      final log = widget.journey.logs[i];
      final day = log.dateKey == null ? null : dayService.getDayByDateKey(log.dateKey!);
      // Days are only stored once food is logged, so a log may have no day.
      if (day == null) continue;
      days.add(day);
      var data = _getCaloriesAndStepDataByLog(day, log);
      barMetaData.add(data);
      maxY = max(
        maxY,
        max(data.stepGraphValue, data.calorieGraphValue) + 10
      );
      barGroups.add(
        BarChartGroupData(
          x: days.length - 1,
          barsSpace: 6,
          barRods: [
            /// Steps
            BarChartRodData(
              toY: data.stepGraphValue ,
              width: 8.w,
              color: PRIMARY,
              borderRadius: BorderRadius.circular(2),
            ),
            /// Calories (Deficit / Surplus)
            BarChartRodData(
              toY: data.calorieGraphValue,
              width: 8.w,
              color: CALORIE_COLOR,
              borderRadius: BorderRadius.circular(2),
            ),
          ],
        ),
      );
    }

    graphWidth = widthPerPoint * days.length;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return SizedBox(height: 200.h, width: 300.w, child: const Center(child: LoadingPage()));
    }
    if (_error != null) {
      return SizedBox(
        height: 220.h,
        width: 300.w,
        child: ErrorRetryView(error: _error!, onRetry: _setUpUi),
      );
    }
    if (barGroups.isEmpty) {
      return SizedBox(
        height: 200.h,
        child: Column(
          children: [
            Expanded(child: empty),
            Text(
              "No journey log found !!",
              style: TextStyle(
                color: TEXT_TERTIARY,
                fontWeight: FontWeight.w400,
                fontSize: 12.sp,
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 200.h,
      width: graphWidth.w,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w),
        child: BarChart(
          BarChartData(
            minY: -100,
            maxY: 100,
            alignment: BarChartAlignment.spaceBetween,
            barGroups: barGroups,
            gridData: FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  var label = '';
                  var labelData = '';
                  if(rodIndex == 0) // step
                  {
                    label = 'Steps';
                    labelData = "${barMetaData[groupIndex].stepsPercentage}%";
                  }
                  else
                  {
                    switch (mode) {
                      case JourneyMode.cut:
                        label = "Deficit";
                        break;
                      case JourneyMode.bulk:
                        label = "Surplus";
                        break;
                      case JourneyMode.maintenance:
                        label = "Deviation";
                        break;
                    }
                    labelData = "${barMetaData[groupIndex].calorieChange} Cal";
                  }
                  return BarTooltipItem(
                      "$label : $labelData",
                      TextStyle(color: TEXT_SECONDARY),
                    );
                },
              ),
            ),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: AxisTitles(),
              topTitles: AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 45.sp,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index >= days.length) return const SizedBox();

                    final date = commonService
                        .getDateString(days[index].dayTime)
                        .split(' ');

                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(height: 4.h),
                        Text(
                          date[0],
                          style: TextStyle(
                            color: TEXT_TERTIARY,
                            fontSize: 10.sp,
                          ),
                        ),
                        Text(
                          "${date[1].substring(0, 3)} ${date[2]}",
                          style: TextStyle(
                            color: TEXT_TERTIARY,
                            fontSize: 10.sp,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            )
          ),
        ),
      ),
    );
  }
}

class _DataRepresentation {
  double calorieGraphValue;
  double stepGraphValue;
  double caloriePercentage;
  double calorieChange;
  double stepsPercentage;
  _DataRepresentation({required this.calorieGraphValue,required this.stepGraphValue,required this.caloriePercentage,required this.stepsPercentage,required this.calorieChange});
}