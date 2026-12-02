import 'package:flutter/material.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/src/features/Coach/services/trainer.agent.service.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/src/features/Workout/widgets/selectWorkout.dart';
import 'package:performance_tracker/src/features/Workout/widgets/workout.component.dart';
import 'package:performance_tracker/src/features/Workout/pages/advices.page.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/src/features/Workout/pages/workouts.page.dart';
import 'package:performance_tracker/src/features/Workout/pages/routines.page.dart';
import 'package:performance_tracker/src/features/Workout/pages/fatigue.page.dart';

class TrainingModulePage extends StatefulWidget {
  const TrainingModulePage({super.key});

  @override
  State<TrainingModulePage> createState() => TrainingModulePageState();
}

class TrainingModulePageState extends State<TrainingModulePage> {
  final workoutService = locator<WorkoutService>();
  final routineService = locator<RoutineService>();
  final userService = locator<UserService>();
  final buttonDecor = ElevatedButton.styleFrom(
    elevation: 0,
    shadowColor: Colors.transparent,
    shape: RoundedRectangleBorder(side: BorderSide.none),
  );
  final addFromButtonDecor = ElevatedButton.styleFrom(
    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
    minimumSize: Size(0, 0),
    textStyle: TextStyle(fontSize: 14.sp),
    elevation: 0,
    shadowColor: Colors.transparent,
  );
  Routine? routine;
  List<Workout> workouts = [];
  User? user;
  bool isLoaded = false;
  Object? loadError;

  /// Today's workouts the user collapsed; every other one shows its sets, so
  /// newly added workouts start expanded.
  final Set<int> collapsedIds = {};

  bool get allCollapsed =>
      workouts.isNotEmpty && workouts.every((w) => collapsedIds.contains(w.id));

  void toggleAll() => setState(() {
    if (allCollapsed) {
      collapsedIds.clear();
    } else {
      collapsedIds.addAll(workouts.map((w) => w.id));
    }
  });

  void toggleWorkout(Workout work) => setState(() {
    if (!collapsedIds.remove(work.id)) collapsedIds.add(work.id);
  });

  @override
  void initState() {
    setRoutineUi();
    super.initState();
  }

  /// Loads today's session (the day's routine) and its workouts.
  Future<void> setRoutineUi() async {
    try {
      final results = await Future.wait([
        userService.getUserData(),
        routineService.getDayRoutine(DateTime.now()),
      ]);
      user = results[0] as User;
      routine = results[1] as Routine;
      workouts = await routineService.getRoutinesWorkouts(routine!);
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    if (!isLoaded) {
      isLoaded = true;
      await Future.delayed(
        Duration(milliseconds: WAITING_PERIOD_PAGE_SWITCH_MS),
      );
    }
    refreshState();
  }

  Future<void> _retry() async {
    setState(() => isLoaded = false);
    await setRoutineUi();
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
        scrolledUnderElevation: 0,
        backgroundColor: BACKGROUND,
        title: Padding(
          padding: EdgeInsets.symmetric(vertical: 12.0.r),
          child: Text(
            "Hi, ${user?.name ?? ""}",
            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 23.sp),
          ),
        ),
      ),
      body: !isLoaded
          ? LoadingPage()
          : loadError != null && routine == null
          ? ErrorRetryView(error: loadError!, onRetry: _retry)
          : RefreshIndicator(
              color: PRIMARY,
              onRefresh: setRoutineUi,
              child: SingleChildScrollView(
                physics: AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: EdgeInsets.all(14.0.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 10.h),
                      Text(
                        "Manage",
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 20),
                      SingleChildScrollView(
                        physics: AlwaysScrollableScrollPhysics(),
                        scrollDirection: Axis.horizontal,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Material(
                                  color: SURFACE2,
                                  borderRadius: BorderRadius.circular(12.r),
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => RoutinesPage(),
                                        ),
                                      );
                                    },
                                    child: SizedBox(
                                      height: 60.h,
                                      width: 140.w,
                                      child: Padding(
                                        padding: const EdgeInsets.all(14.0),
                                        child: Row(
                                          children: [
                                            Icon(
                                              FontAwesomeIcons.solidCalendar,
                                              size: 16.sp,
                                              color: TEXT_SECONDARY,
                                            ),
                                            SizedBox(width: 20.w),
                                            Text(
                                              "Routines",
                                              style: TextStyle(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Material(
                                  color: SURFACE2,
                                  borderRadius: BorderRadius.circular(12.r),
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => WorkoutsPage(),
                                        ),
                                      );
                                    },
                                    child: SizedBox(
                                      height: 60.h,
                                      width: 140.w,
                                      child: Padding(
                                        padding: const EdgeInsets.all(14.0),
                                        child: Row(
                                          children: [
                                            Icon(
                                              FontAwesomeIcons.layerGroup,
                                              size: 16.sp,
                                              color: TEXT_SECONDARY,
                                            ),
                                            SizedBox(width: 20.w),
                                            Text(
                                              "Workouts",
                                              style: TextStyle(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Material(
                                  color: SURFACE2,
                                  borderRadius: BorderRadius.circular(12.r),
                                  child: InkWell(
                                    onTap: () {
                                      handleNavigateToAdvices();
                                    },
                                    child: SizedBox(
                                      height: 60.h,
                                      width: 140.w,
                                      child: Padding(
                                        padding: const EdgeInsets.all(14.0),
                                        child: Row(
                                          children: [
                                            Icon(
                                              FontAwesomeIcons.brain,
                                              size: 16.sp,
                                              color: TEXT_SECONDARY,
                                            ),
                                            SizedBox(width: 20.w),
                                            Text(
                                              "Advices",
                                              style: TextStyle(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Material(
                                  color: SURFACE2,
                                  borderRadius: BorderRadius.circular(12.r),
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => FatiguePage(),
                                        ),
                                      );
                                    },
                                    child: SizedBox(
                                      height: 60.h,
                                      width: 140.w,
                                      child: Padding(
                                        padding: const EdgeInsets.all(14.0),
                                        child: Row(
                                          children: [
                                            Icon(
                                              FontAwesomeIcons.fireFlameCurved,
                                              size: 16.sp,
                                              color: TEXT_SECONDARY,
                                            ),
                                            SizedBox(width: 20.w),
                                            Text(
                                              "Fatigue",
                                              style: TextStyle(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "Todays workouts",
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (workouts.isNotEmpty) ...[
                            TextButton.icon(
                              onPressed: toggleAll,
                              style: TextButton.styleFrom(
                                backgroundColor: SURFACE2,
                                foregroundColor: TEXT_SECONDARY,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10.w,
                                  vertical: 6.h,
                                ),
                                minimumSize: Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                              ),
                              icon: Icon(
                                allCollapsed
                                    ? Icons.unfold_more
                                    : Icons.unfold_less,
                                size: 18.sp,
                              ),
                              label: Text(
                                allCollapsed ? "Expand all" : "Collapse all",
                                style: TextStyle(fontSize: 13.sp),
                              ),
                            ),
                            SizedBox(width: 8.w),
                          ],
                          IconButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PRIMARY,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: Size(5.w, 5.h),
                            ),
                            onPressed: () {
                              handleAddWorkout();
                            },
                            icon: Icon(
                              FontAwesomeIcons.plus,
                              size: 15.sp,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 20.h),
                      // Workouts stay in the order they were added.
                      Column(
                        children: [
                          for (final work in workouts)
                            Padding(
                              key: ValueKey(work.id),
                              padding: EdgeInsets.only(bottom: 10.h),
                              child: WorkoutComponent(
                                workout: work,
                                expanded: !collapsedIds.contains(work.id),
                                onToggle: () => toggleWorkout(work),
                                onRemove: () => handleRemoveWorkout(work),
                                onUpdated: (removed) {
                                  // Deleted from its details page: reload.
                                  if (removed) setRoutineUi();
                                },
                              ),
                            ),
                        ],
                      ),

                      if (workouts.isEmpty) ...[
                        Container(
                          width: double.infinity,
                          height: 100.h,
                          decoration: BoxDecoration(
                            color: SURFACE2,
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                FontAwesomeIcons.faceGrinWink,
                                color: TEXT_SECONDARY,
                              ),
                              SizedBox(height: 10.h),
                              Text(
                                "Add some workouts to get started",
                                style: TextStyle(color: TEXT_TERTIARY),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  handleRemoveWorkout(Workout work) async {
    final updated = await runWithLoader(
      context,
      () => routineService.removeWorkoutFromDay(DateTime.now(), work.id),
    );
    if (updated == null || !mounted) return;
    routine = updated;
    workouts.removeWhere((w) => w.id == work.id);
    collapsedIds.remove(work.id);
    setState(() {});
  }

  var trainerService = locator<TrainerAgentService>();
  handleNavigateToAdvices() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => AdvicesPage()));
  }

  handleAddWorkout() async {
    final selected = List<Workout>.of(workouts);
    await showWorkoutPickerSheet(
      context,
      selectedWorkouts: selected,
      includeRoutines: true,
    );
    if (!mounted) return;
    final present = workouts.map((w) => w.id).toSet();
    final added = <int>[
      for (final w in selected)
        if (present.add(w.id)) w.id,
    ];
    if (added.isEmpty) return;
    final updated = await runWithLoader(context, () async {
      final session = await routineService.addWorkoutsToDay(
        DateTime.now(),
        added,
      );
      return (session, await routineService.getRoutinesWorkouts(session));
    });
    if (updated == null || !mounted) return;
    routine = updated.$1;
    workouts = updated.$2;
    setState(() {});
  }
}
