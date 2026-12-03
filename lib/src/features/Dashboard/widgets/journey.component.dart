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
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/journey.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/goals.widget.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/journeyIntroduction.dart';
import 'package:performance_tracker/src/components/async.components.dart';

/// The ongoing journey's progress, or an introduction with a button to start
/// one.
class JourneyComponent extends StatefulWidget {
  /// Called with the ongoing journey after it is started, logged, stopped or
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
  var dayService = locator<DayService>();
  Journey? currentJourney;
  User? user;
  UserGoal? goal;
  double caloriesTotal = 0;
  int estimatedDays = 0;
  int stepsTotal = 0;
  double caloriesAchievePercent = 0;
  double stepAchievePercent = 0;
  double calDiffAchievedToday = 0;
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
      user = await userService.getUserData();
      _show(journeyService.getActiveJourney());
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

  /// Computes the card's numbers from [journey]'s logged progress.
  void _show(Journey? journey) {
    currentJourney = journey;
    if (journey == null) return;
    // Every calculation uses the goal the journey was started with.
    goal = journeyService.getJourneyGoal(journey);
    mode = userGoalService.getJourneyMode(user!, goal!);
    if (isMaintenance) {
      // No weight to reach: the goal is to stay near maintenance for a set
      // number of adherent days.
      adheredDays = _countAdheredDays(journey);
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
          (journey.userAtStart.weight - goal!.targetWeight).abs() *
          CALORIES_IN_1KG_FAT;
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
  }

  /// Counts how many logged days stayed within the maintenance tolerance.
  int _countAdheredDays(Journey journey) {
    var count = 0;
    for (final log in journey.logs) {
      final day = log.dateKey == null ? null : dayService.getDayByDateKey(log.dateKey!);
      if (day == null) continue;
      final cals = dayService.getDaysCalories(day).calories;
      // Maintenance for that day, using the user as logged on that day.
      final maintenance = dayService.getMaintenanceCalories(day, log.userAtDay);
      if (userGoalService.isWithinMaintenance(cals, maintenance)) {
        count++;
      }
    }
    return count;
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
    currentJourney!.status = JourneyStatus.failed;
    currentJourney!.reasonToStop = reason;
    await journeyService.updateJourney(currentJourney!);
    _show(null);
    refreshState();
    widget.onChange?.call(null);
  }

  /// Adds today's calories and steps to the ongoing journey (or updates
  /// today's entry if it was already logged today).
  handleLogJourney() async {
    final journey = currentJourney!;
    var nowDateString = commonService.getDateString(DateTime.now());
    var lastLoggedDate = commonService.getDateString(
      journey.lastUpdated ?? journey.startDate,
    );
    var day = await dayService.getDayDataByDate(DateTime.now());
    var todayKey = commonService.getDateKey(day!.dayTime);
    var macros = dayService.getDaysCalories(day);
    final todaySteps = day.activity?.steps ?? 0;
    var maintenance = userGoalService.fetchMaintenanceCalories(
      user!,
      steps: todaySteps,
      macros,
    );
    var calToday = macros.calories;
    switch (mode) {
      case JourneyMode.cut:
        calDiffAchievedToday = maintenance - calToday;
        break;
      case JourneyMode.bulk:
        calDiffAchievedToday = calToday - maintenance;
        break;
      case JourneyMode.maintenance:
        // Progress is measured by adherent days, not accumulated calories.
        calDiffAchievedToday = 0;
        break;
    }

    journey.lastCaloriesValue ??= 0;
    journey.lastStepValue ??= 0;
    if (nowDateString != lastLoggedDate) {
      // logging a new log
      journey.lastCaloriesValue = journey.caloriesChangeAchieved;
      journey.lastStepValue = journey.stepsWalked;

      journey.caloriesChangeAchieved += calDiffAchievedToday;
      journey.stepsWalked += todaySteps;
      journey.logs.add(JourneyLog(dateKey: todayKey, userAtDay: user!));
    } else {
      // updating log
      journey.caloriesChangeAchieved =
          journey.lastCaloriesValue! + calDiffAchievedToday;
      journey.stepsWalked = journey.lastStepValue! + todaySteps;
      if (journey.logs.isEmpty) {
        journey.logs.add(JourneyLog(dateKey: todayKey, userAtDay: user!));
      }
      final lastLog = journey.logs.last;
      // if today and last log day is not same
      lastLog.dateKey = todayKey;
      lastLog.userAtDay = user!;
    }
    await journeyService.updateJourney(journey);
    if (!mounted) return;
    _show(journey);
    refreshState();
    widget.onChange?.call(journey);
  }

  handleCompleteJourney() async {
    currentJourney!.status = JourneyStatus.completed;
    await journeyService.updateJourney(currentJourney!);
    if (!mounted) return;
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
    user = await userService.getUserData();
    var newJourney = Journey(
      startDate: DateTime.now(),
      userAtStart: user!,
      caloriesChangeAchieved: 0,
      stepsWalked: 0,
      logs: [],
      status: JourneyStatus.onProgress,
      // The goal just confirmed in the dialog; locked until the journey ends.
      goalId: userGoalService.getActiveGoal().id,
    );
    newJourney.lastUpdated = newJourney.startDate;
    await journeyService.createJourney(newJourney);
    if (!mounted) return;
    _show(journeyService.getActiveJourney());
    refreshState();
    widget.onChange?.call(currentJourney);
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  String get _modeLabel => switch (mode) {
    JourneyMode.cut => 'Cut',
    JourneyMode.bulk => 'Bulk',
    JourneyMode.maintenance => 'Maintain',
  };

  IconData get _modeIcon => switch (mode) {
    JourneyMode.cut => Icons.trending_down_rounded,
    JourneyMode.bulk => Icons.trending_up_rounded,
    JourneyMode.maintenance => Icons.balance_rounded,
  };

  /// 1 on the day the journey started.
  int get _dayNumber {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = DateUtils.dateOnly(currentJourney!.startDate.toLocal());
    return (today.difference(start).inDays + 1).clamp(1, 1 << 30);
  }

  /// 12345 -> "12,345".
  String _fmt(num n) => n.round().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: SURFACE2,
    borderRadius: BorderRadius.circular(8.r),
  );

  ButtonStyle _buttonStyle({
    required Color background,
    required Color foreground,
  }) => FilledButton.styleFrom(
    backgroundColor: background,
    foregroundColor: foreground,
    elevation: 0,
    padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 12.w),
    textStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
  );

  @override
  Widget build(BuildContext context) {
    if (!isLoaded) return const _JourneySkeleton();
    if (loadError != null) {
      return Container(
        decoration: _cardDecoration,
        height: 220.h,
        child: ErrorRetryView(
          error: loadError!,
          onRetry: () {
            setState(() => isLoaded = false);
            setupUi();
          },
        ),
      );
    }
    if (currentJourney == null) return _buildIntro();
    return _buildActive(currentJourney!);
  }

  Widget _buildIntro() {
    return Container(
      decoration: _cardDecoration,
      padding: EdgeInsets.all(14.r),
      child: Column(
        children: [
          JourneyIntroduction(),
          SizedBox(height: 14.h),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => handleCreateJourney(),
              icon: Icon(Icons.flag_rounded, size: 18.sp),
              label: Text('Start Journey'),
              style: _buttonStyle(
                background: PRIMARY,
                foreground: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActive(Journey journey) {
    final finished = didJourneyFinished();
    // Beginner, Pro, Advanced or Conquer, by overall progress.
    final tier =
        journeyService.getBadge(journeyCompleted) ?? journeyService.conquerBadge;
    final achieved = journey.caloriesChangeAchieved;
    final caloriesLeft = (caloriesTotal - achieved).clamp(0, double.infinity);
    final stepsLeft = (stepsTotal - journey.stepsWalked).clamp(
      0,
      double.infinity,
    );

    return Container(
      width: double.infinity,
      decoration: _cardDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header and progress ring, on a soft brand tint.
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  PRIMARY.withValues(alpha: 0.12),
                  PRIMARY.withValues(alpha: 0.02),
                ],
              ),
            ),
            padding: EdgeInsets.fromLTRB(14.w, 6.h, 4.w, 16.h),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      'Your Journey',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: TEXT_PRIMARY,
                      ),
                    ),
                    const Spacer(),
                    // Keeps the row's height when the menu is hidden.
                    SizedBox(
                      height: 40.r,
                      child: finished
                          ? null
                          : PopupMenuButton<String>(
                              icon: Icon(
                                Icons.more_horiz_rounded,
                                color: TEXT_SECONDARY,
                              ),
                              color: SURFACE2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              onSelected: (value) {
                                if (value == 'stop') handleStopJourney();
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'stop',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.stop_circle_outlined,
                                        size: 18.sp,
                                        color: Colors.redAccent,
                                      ),
                                      SizedBox(width: 10.w),
                                      Text(
                                        'Stop journey',
                                        style: TextStyle(
                                          color: Colors.redAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
                SizedBox(height: 6.h),
                Row(
                  children: [
                    _ProgressRing(
                      percent: journeyCompleted,
                      size: 96.r,
                    ),
                    SizedBox(width: 18.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (finished)
                            Text(
                              'Goal reached \u{1F389}',
                              style: TextStyle(
                                fontSize: 22.sp,
                                fontWeight: FontWeight.w700,
                                color: TEXT_PRIMARY,
                              ),
                            )
                          else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  _fmt(estimatedDays),
                                  style: TextStyle(
                                    fontSize: 32.sp,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                    color: TEXT_PRIMARY,
                                  ),
                                ),
                                SizedBox(width: 6.w),
                                Text(
                                  estimatedDays == 1
                                      ? 'day to go'
                                      : 'days to go',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500,
                                    color: TEXT_SECONDARY,
                                  ),
                                ),
                              ],
                            ),
                          SizedBox(height: 4.h),
                          Text(
                            'Day $_dayNumber of your journey',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: TEXT_TERTIARY,
                            ),
                          ),
                          SizedBox(height: 10.h),
                          Wrap(
                            spacing: 6.w,
                            runSpacing: 6.h,
                            children: [
                              _JourneyPill(
                                icon: Icons.military_tech_rounded,
                                label: tier.title,
                                color: const Color(0xFFB8860B),
                              ),
                              _JourneyPill(
                                icon: _modeIcon,
                                label: _modeLabel,
                                color: PRIMARY,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(14.r),
            child: Column(
              children: [
                if (isMaintenance)
                  _JourneyMetric(
                    icon: Icons.event_available_rounded,
                    color: CALORIE_COLOR,
                    label: 'Days on track',
                    remaining: '${_fmt(estimatedDays)} to go',
                    detail:
                        '$adheredDays / $maintenanceTargetDays days on track',
                    percent: caloriesAchievePercent,
                  )
                else
                  _JourneyMetric(
                    icon: FontAwesomeIcons.fire,
                    color: CALORIE_COLOR,
                    label: mode == JourneyMode.cut
                        ? 'Calories to cut'
                        : 'Calories to gain',
                    remaining: '${_fmt(caloriesLeft)} cal left',
                    detail: achieved >= 0
                        ? '${_fmt(achieved)} / ${_fmt(caloriesTotal)} cal'
                        : '0 / ${_fmt(caloriesTotal + achieved)} cal',
                    percent: caloriesAchievePercent,
                  ),
                SizedBox(height: 10.h),
                _JourneyMetric(
                  icon: FontAwesomeIcons.shoePrints,
                  iconQuarterTurns: 3,
                  color: PRIMARY,
                  label: 'Steps',
                  remaining: '${_fmt(stepsLeft)} left',
                  detail:
                      '${_fmt(journey.stepsWalked)} / ${_fmt(stepsTotal)} steps',
                  percent: stepAchievePercent,
                ),
                SizedBox(height: 14.h),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => handleLogJourney(),
                        icon: Icon(Icons.add_task_rounded, size: 18.sp),
                        label: Text('Log Progress'),
                        style: _buttonStyle(
                          background: PRIMARY.withValues(alpha: 0.10),
                          foreground: PRIMARY,
                        ),
                      ),
                    ),
                    if (finished) ...[
                      SizedBox(width: 10.w),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => handleCompleteJourney(),
                          icon: Icon(Icons.emoji_events_rounded, size: 18.sp),
                          label: Text('Complete'),
                          style: _buttonStyle(
                            background: Colors.green.shade600,
                            foreground: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pulsing placeholder laid out like the active journey card, so the
/// dashboard doesn't jump when the journey arrives. Each bone is sized by an
/// invisible copy of the real text or widget it stands in for.
class _JourneySkeleton extends StatefulWidget {
  const _JourneySkeleton();

  @override
  State<_JourneySkeleton> createState() => _JourneySkeletonState();
}

class _JourneySkeletonState extends State<_JourneySkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);
  late final Animation<double> _opacity = Tween<double>(
    begin: 0.45,
    end: 1,
  ).animate(_pulse);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// A placeholder exactly the size of [sizer], which is laid out but not
  /// shown. [inset] trims the painted bone vertically (for text lines).
  Widget _bone(
    Widget sizer, {
    double radius = 6,
    bool circle = false,
    double inset = 0,
  }) {
    return Stack(
      children: [
        IgnorePointer(child: Opacity(opacity: 0, child: sizer)),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: inset),
            child: FadeTransition(
              opacity: _opacity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: BORDER_PRIMARY.withValues(alpha: 0.6),
                  shape: circle ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: circle
                      ? null
                      : BorderRadius.circular(radius.r),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _textBone(String text, TextStyle style) =>
      _bone(Text(text, style: style), inset: 2.h);

  Widget _pillBone(String label) => _bone(
    _JourneyPill(icon: Icons.circle, label: label, color: PRIMARY),
    radius: 20,
  );

  Widget _metricBone(String label, String remaining, String detail) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: SURFACE,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _bone(SizedBox(width: 32.r, height: 32.r), circle: true),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _textBone(
                      label,
                      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
                    ),
                    _textBone(remaining, TextStyle(fontSize: 12.sp)),
                  ],
                ),
              ),
              _textBone(
                '00%',
                TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          _bone(SizedBox(width: double.infinity, height: 8.h), radius: 8),
          SizedBox(height: 6.h),
          _textBone(detail, TextStyle(fontSize: 11.sp)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(8.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  PRIMARY.withValues(alpha: 0.12),
                  PRIMARY.withValues(alpha: 0.02),
                ],
              ),
            ),
            padding: EdgeInsets.fromLTRB(14.w, 6.h, 4.w, 16.h),
            child: Column(
              children: [
                Row(
                  children: [
                    _textBone(
                      'Your Journey',
                      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    SizedBox(height: 40.r),
                  ],
                ),
                SizedBox(height: 6.h),
                Row(
                  children: [
                    _bone(SizedBox(width: 96.r, height: 96.r), circle: true),
                    SizedBox(width: 18.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _bone(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '000',
                                  style: TextStyle(
                                    fontSize: 32.sp,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(width: 6.w),
                                Text(
                                  'days to go',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            inset: 4.h,
                          ),
                          SizedBox(height: 4.h),
                          _textBone(
                            'Day 00 of your journey',
                            TextStyle(fontSize: 12.sp),
                          ),
                          SizedBox(height: 10.h),
                          Wrap(
                            spacing: 6.w,
                            runSpacing: 6.h,
                            children: [
                              _pillBone('Beginner'),
                              _pillBone('Maintain'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(14.r),
            child: Column(
              children: [
                _metricBone(
                  'Calories to cut',
                  '00,000 cal left',
                  '00,000 / 00,000 cal',
                ),
                SizedBox(height: 10.h),
                _metricBone(
                  'Steps',
                  '000,000 left',
                  '000,000 / 000,000 steps',
                ),
                SizedBox(height: 14.h),
                _bone(
                  FilledButton.icon(
                    onPressed: () {},
                    icon: Icon(Icons.add_task_rounded, size: 18.sp),
                    label: const Text('Log Progress'),
                    style: FilledButton.styleFrom(
                      // Default min height, full width like the real row.
                      minimumSize: const Size(double.infinity, 40),
                      padding: EdgeInsets.symmetric(
                        vertical: 12.h,
                        horizontal: 12.w,
                      ),
                      textStyle: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  radius: 8,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Small rounded label: an icon and text in [color] on a tint of it.
class _JourneyPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _JourneyPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: color),
          SizedBox(width: 4.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Overall progress as an animated ring with the percentage, counting up, in
/// the middle.
class _ProgressRing extends StatelessWidget {
  final double percent;
  final double size;
  const _ProgressRing({required this.percent, required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (percent / 100).clamp(0, 1)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: value,
              strokeWidth: 8.r,
              strokeCap: StrokeCap.round,
              color: PRIMARY,
              backgroundColor: PRIMARY.withValues(alpha: 0.12),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(value * 100).round()}%',
                    style: TextStyle(
                      fontSize: 22.sp,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: TEXT_PRIMARY,
                    ),
                  ),
                  Text(
                    'complete',
                    style: TextStyle(fontSize: 10.sp, color: TEXT_SECONDARY),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One journey target: what is left, an animated bar and the totals.
class _JourneyMetric extends StatelessWidget {
  final IconData icon;
  final int iconQuarterTurns;
  final Color color;
  final String label;
  final String remaining;
  final String detail;
  final double percent;
  const _JourneyMetric({
    required this.icon,
    this.iconQuarterTurns = 0,
    required this.color,
    required this.label,
    required this.remaining,
    required this.detail,
    required this.percent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: SURFACE,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32.r,
                height: 32.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: RotatedBox(
                  quarterTurns: iconQuarterTurns,
                  child: Icon(icon, size: 14.sp, color: color),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: TEXT_PRIMARY,
                      ),
                    ),
                    Text(
                      remaining,
                      style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
                    ),
                  ],
                ),
              ),
              Text(
                '${percent.round()}%',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: (percent / 100).clamp(0, 1)),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 8.h,
              borderRadius: BorderRadius.circular(8.r),
              color: color,
              backgroundColor: color.withValues(alpha: 0.12),
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            detail,
            style: TextStyle(fontSize: 11.sp, color: TEXT_TERTIARY),
          ),
        ],
      ),
    );
  }
}
