import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/features/Dashboard/models/journey.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/goals.widget.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/journeyIntroduction.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';

/// The ongoing journey's progress (computed by the backend), or an
/// introduction with a button to start one.
class JourneyComponent extends StatefulWidget {
  /// Called with the ongoing journey after it is started, synced, stopped or
  /// completed (null when none is ongoing any more).
  final void Function(Journey? journey)? onChange;

  /// Change it to make the card reload (e.g. after the dashboard refreshes).
  final int refreshToken;
  const JourneyComponent({super.key, required this.onChange, this.refreshToken = 0});
  @override
  _JourneyComponentState createState() => _JourneyComponentState();
}

class _JourneyComponentState extends State<JourneyComponent> {
  var journeyService = locator<JourneyService>();
  var userService = locator<UserService>();
  var userGoalService = locator<UserGoalsService>();
  var commonService = locator<CommonService>();
  final rumColor = Color(0xFF8B0000);
  final Color goldColor = Color(0xFFFFD700);
  Journey? currentJourney;
  User? user;
  UserGoal? goal;
  double caloriesTotal = 0;
  int estimatedDays = 0;
  int stepsTotal = 0;
  double caloriesAchievePercent = 0;
  double stepAchievePercent = 0;
  JourneyBadge? currentBadge;
  bool isLoaded = false;
  Object? loadError;
  double journeyCompleted = 0;
  JourneyMode mode = JourneyMode.cut;
  int adheredDays = 0;
  int maintenanceTargetDays = MAINTENANCE_JOURNEY_DAYS;
  bool get isMaintenance => mode == JourneyMode.maintenance;
  @override
  void initState() {
    super.initState();
    setupUi();
  }

  @override
  void didUpdateWidget(covariant JourneyComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) setupUi();
  }

  /// Loads the ongoing journey. Later reloads keep the card on screen.
  Future<void> setupUi() async {
    try {
      final results = await Future.wait([
        journeyService.getActiveJourney(),
        userService.getUserData(),
      ]);
      user = results[1] as User;
      _show(results[0] as Journey?);
      loadError = null;
    } catch (e) {
      if (!isLoaded) {
        loadError = e;
      } else {
        showErrorToast(e);
      }
    }
    isLoaded = true;
    refreshState();
  }

  /// Computes the card's numbers from [journey]'s backend progress.
  void _show(Journey? journey) {
    currentJourney = journey;
    if (journey == null) return;
    final progress = journey.progress;
    // Every calculation uses the goal the journey was started with.
    goal = journeyService.getJourneyGoal(journey);
    mode = progress.mode ?? userGoalService.getJourneyMode(user!, goal!);
    final startWeight = journey.startWeight ?? user!.weight;
    if (isMaintenance) {
      // No weight to reach: the goal is to stay near maintenance for a set
      // number of adherent days.
      adheredDays = progress.adheredDays ?? 0;
      estimatedDays =
          (maintenanceTargetDays - adheredDays).clamp(0, maintenanceTargetDays);
      stepsTotal = maintenanceTargetDays * goal!.stepGoal;
      caloriesAchievePercent = commonService
          .getPercentage(
            maintenanceTargetDays.toDouble(),
            adheredDays.toDouble(),
          )
          .roundToDouble()
          .clamp(0, 100);
    } else {
      caloriesTotal =
          (startWeight - goal!.targetWeight).abs() * CALORIES_IN_1KG_FAT;
      estimatedDays = goal!.caloricChangeGoal <= 0
          ? 0
          : ((caloriesTotal - journey.caloriesChangeAchieved) /
                    goal!.caloricChangeGoal)
                .round()
                .clamp(0, 1 << 30);
      stepsTotal = estimatedDays * goal!.stepGoal;
      caloriesAchievePercent = commonService
          .getPercentage(caloriesTotal, journey.caloriesChangeAchieved)
          .roundToDouble()
          .clamp(0, 100);
    }
    // With no days left the step target is met too.
    stepAchievePercent = stepsTotal == 0
        ? (caloriesAchievePercent >= 100 ? 100 : 0)
        : commonService
              .getPercentage(
                stepsTotal.toDouble(),
                journey.stepsWalked.toDouble(),
              )
              .roundToDouble()
              .clamp(0, 100);
    journeyCompleted = (caloriesAchievePercent + stepAchievePercent) / 2;
    currentBadge =
        journeyService.getBadge(journeyCompleted) ?? journeyService.conquerBadge;
  }

  handleStopJourney() async {
    String? reason = await showDialog<String>(
      context: context,
      builder: (context) {
        TextEditingController reasonController = TextEditingController();
        return AlertDialog(
          backgroundColor: SURFACE2,
          title: Text('Reason'),
          content: TextField(
            controller: reasonController,
            decoration: InputDecoration(hintText: 'Why ??'),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(reasonController.text.trim());
              },
              style: ElevatedButton.styleFrom(elevation: 0),
              child: Text('Submit'),
            ),
          ],
        );
      },
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    final ended = await runWithLoader(
      context,
      () => journeyService.stopJourney(currentJourney!, reason),
      message: 'Stopping journey',
    );
    if (ended == null) return;
    _show(null);
    refreshState();
    widget.onChange?.call(null);
  }

  /// Syncs recent steps from the device and reloads the journey, whose
  /// progress the backend recomputes from the logged days.
  handleLogJourney() async {
    final journey = await runWithLoader(
      context,
      () => journeyService.refreshActiveJourney(),
      message: 'Syncing progress',
    );
    if (journey == null || !mounted) return;
    _show(journey);
    refreshState();
    widget.onChange?.call(journey);
  }

  handleCompleteJourney() async {
    final ended = await runWithLoader(
      context,
      () => journeyService.completeJourney(currentJourney!),
      message: 'Completing journey',
    );
    if (ended == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Journey completed. Congratulations!'),
        showCloseIcon: true,
      ),
    );
    _show(null);
    refreshState();
    widget.onChange?.call(null);
  }

  bool didJourneyFinished() {
    return journeyCompleted >= 100;
  }

  void handleCreateJourney() async {
    bool? didUpdate = await showDialog(
      context: context,
      builder: (context) => Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.0.r),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color: SURFACE2,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Column(
                children: [
                  Padding(
                    padding:  EdgeInsets.symmetric(horizontal: 8.0.w,vertical: 8.0.h),
                    child: Material(
                      color: SURFACE2,
                      borderRadius: BorderRadius.circular(8.r),
                      child: GoalsWidget(user: user!, onUpdate: () {}),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop(true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SURFACE,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                    ),
                    child: Text("Start",style: TextStyle(color: TEXT_PRIMARY),),
                  ),
                  SizedBox(height: 10.h),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (didUpdate != true || !mounted) return;
    // Measured against the active goal (just confirmed in the dialog), which
    // stays locked until the journey ends.
    final journey = await runWithLoader(
      context,
      () => journeyService.startJourney(),
      message: 'Starting journey',
    );
    if (journey == null || !mounted) return;
    _show(journey);
    refreshState();
    widget.onChange?.call(journey);
  }

  List<PieChartSectionData> _getSections() {
    return [
      PieChartSectionData(
        color: PRIMARY,
        value: journeyCompleted,
        title: '',
        radius: 10.r,
        titleStyle: TextStyle(color: SURFACE, fontWeight: FontWeight.bold),
      ),
      PieChartSectionData(
        color: BORDER_PRIMARY,
        value: (100 - journeyCompleted).clamp(0, 100),
        title: '',
        radius: 10.r,
        titleStyle: TextStyle(color: SURFACE, fontWeight: FontWeight.bold),
      ),
    ];
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      child: !isLoaded
          ? LoadingPage()
          : loadError != null
          ? Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8.r),
                color: SURFACE2,
              ),
              height: 220.h,
              child: ErrorRetryView(
                error: loadError!,
                onRetry: () {
                  setState(() => isLoaded = false);
                  setupUi();
                },
              ),
            )
          : currentJourney == null
          ? Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8.r),
                color: SURFACE2,
              ),
              child: Padding(
                padding: EdgeInsets.all(12.0.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    JourneyIntroduction(),
                    SizedBox(height: 10.h),
                    ElevatedButton(
                      onPressed: () {
                        handleCreateJourney();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SURFACE,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: Text("Start Journey",style: TextStyle(color: TEXT_PRIMARY),),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: SURFACE2,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(14.0.r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              height: 100.h,
                              width: 100.h,
                              child: Stack(
                                children: [
                                  PieChart(
                                    key: ValueKey(journeyCompleted),
                                    PieChartData(
                                      sections: _getSections(),
                                      sectionsSpace: 0,
                                      centerSpaceRadius: 45.r,
                                      startDegreeOffset: -90,
                                    ),
                                  ),
                                  Center(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.transparent,
                                        image: DecorationImage(
                                          image: (currentBadge ?? journeyService.conquerBadge).badgeImage.image,
                                          fit: BoxFit.contain,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          100.r,
                                        ),
                                      ),
                                      height: 70.h,
                                      width: 70.h,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Padding(
                              padding: EdgeInsets.all(12.0.h),
                              child: Column(
                                children: [
                                  Text(
                                    "$estimatedDays",
                                    style: TextStyle(
                                      fontSize: 20.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    "Days Remaining",
                                    style: TextStyle(
                                      color: TEXT_SECONDARY,
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(FontAwesomeIcons.fire, size: 15.sp,color: TEXT_SECONDARY,),
                                SizedBox(width: 10.w),
                                Text(
                                  isMaintenance
                                      ? "Days On Track"
                                      : mode == JourneyMode.cut
                                      ? "Calories To Cut"
                                      : "Calories to gain",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 15.sp,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              isMaintenance
                                  ? "$adheredDays / $maintenanceTargetDays days"
                                  : "${(caloriesTotal - currentJourney!.caloriesChangeAchieved).clamp(0, double.infinity).round()} Cal remaining",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 12.sp,
                                color: TEXT_SECONDARY,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 12.0.h),
                          child: SizedBox(
                            height: 20.h,
                            width: double.infinity,
                            child: RotatedBox(
                              quarterTurns: 1,
                              child: BarChart(
                                key: ValueKey(caloriesAchievePercent),
                                BarChartData(
                                  gridData: FlGridData(show: false),
                                  alignment: BarChartAlignment.spaceAround,
                                  maxY: 100,
                                  barTouchData: BarTouchData(enabled: false),
                                  titlesData: FlTitlesData(show: false),
                                  borderData: FlBorderData(show: false),
                                  barGroups: [
                                    BarChartGroupData(
                                      x: 0,
                                      barRods: [
                                        BarChartRodData(
                                          toY: caloriesAchievePercent,
                                          color: rumColor,
                                          width: 20.h,
                                          borderRadius: BorderRadius.circular(
                                            15.r,
                                          ),
                                          backDrawRodData:
                                              BackgroundBarChartRodData(
                                                show: true,
                                                toY:
                                                    100, // Max value for the track
                                                color: Colors
                                                .grey[300],
                                              ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              isMaintenance
                                  ? " $adheredDays / $maintenanceTargetDays days on track"
                                  : " ${currentJourney!.caloriesChangeAchieved >= 0 ? currentJourney!.caloriesChangeAchieved.round() : 0} / ${currentJourney!.caloriesChangeAchieved >= 0 ? caloriesTotal.round() : (caloriesTotal + currentJourney!.caloriesChangeAchieved).round()} Cal",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 12.sp,
                                color: TEXT_TERTIARY,
                              ),
                            ),
                          ],
                        ),
                        // Steps
                        SizedBox(height: 20.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                RotatedBox(
                                  quarterTurns: 3,
                                  child: Icon(
                                    FontAwesomeIcons.shoePrints,
                                    size: 12.sp,
                                    color: TEXT_SECONDARY,
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Text(
                                  "Steps",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 15.sp,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              "${(stepsTotal - currentJourney!.stepsWalked).clamp(0, double.infinity).round()} Steps remaining",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 12.sp,
                                color: TEXT_SECONDARY,
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.h),
                          child: SizedBox(
                            height: 20.h,
                            child: RotatedBox(
                              quarterTurns: 1,
                              child: BarChart(
                                key: ValueKey(stepAchievePercent),
                                BarChartData(
                                  gridData: FlGridData(show: false),
                                  alignment: BarChartAlignment.spaceAround,
                                  maxY: 100,
                                  barTouchData: BarTouchData(enabled: false),
                                  titlesData: FlTitlesData(show: false),
                                  borderData: FlBorderData(show: false),
                                  barGroups: [
                                    BarChartGroupData(
                                      x: 0,
                                      barRods: [
                                        BarChartRodData(
                                          toY: stepAchievePercent,
                                          color: PRIMARY,
                                          width: 20.h,
                                          borderRadius: BorderRadius.circular(
                                            15.r,
                                          ),
                                          backDrawRodData: BackgroundBarChartRodData(
                                            show: true,
                                            toY: 100, // Max value for the track
                                            color: Colors
                                                .grey[300], // Your track color
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              "${currentJourney!.stepsWalked.round()} / ${stepsTotal.round()} Steps",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 12.sp,
                                color: TEXT_TERTIARY,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  handleLogJourney();
                                },
                                style: ElevatedButton.styleFrom(
                                  elevation: 0,
                                  backgroundColor: SURFACE2,
                                  shape: RoundedRectangleBorder(
                                    side: BorderSide(
                                      color: PRIMARY,
                                      width: 0.5,
                                    ),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                ),
                                child: Text("Sync Progress"),
                              ),
                            ),
                          ],
                        ),
                        if (!didJourneyFinished())
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    handleStopJourney();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    elevation: 0,
                                    backgroundColor: SURFACE2,
                                    shape: RoundedRectangleBorder(
                                      side: BorderSide(
                                        color: Colors.redAccent,
                                        width: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                  ),
                                  child: Text(
                                    "Stop Journey",
                                    style: TextStyle(color: Colors.redAccent),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (didJourneyFinished())
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    handleCompleteJourney();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    elevation: 0,
                                    backgroundColor: SURFACE2,
                                    shape: RoundedRectangleBorder(
                                      side: BorderSide(
                                        color: Colors.green,
                                        width: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                  ),
                                  child: Text(
                                    "Complete Journey",
                                    style: TextStyle(color: Colors.green),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        // SizedBox(height: 20.h),
                        // Container(
                        //   decoration: BoxDecoration(
                        //     color: SURFACE,
                        //     borderRadius: BorderRadius.circular(8.r),
                        //   ),
                        //   child: Padding(
                        //     padding: EdgeInsets.all(8.0.r),
                        //     child: Row(
                        //       children: [
                        //         Expanded(
                        //           child: Text(
                        //             "Congratulations on completing your fitness journey! 💪🔥\nYou've pushed through the limits, stayed consistent, and proved that dedication transforms dreams into results. Every drop of sweat, every rep, every step — it all led to this incredible achievement.",
                        //             style: TextStyle(height: 1.8.sp),
                        //           ),
                        //         ),
                        //       ],
                        //     ),
                        //   ),
                        // ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
