import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/app_select.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';
import 'package:performance_tracker/src/features/Workout/widgets/addVolumeDialog.dart';
import 'package:performance_tracker/src/features/Workout/pages/workoutSettings.page.dart';
import 'package:performance_tracker/src/features/Workout/widgets/progressChart.dart';
import 'package:performance_tracker/src/features/Workout/widgets/setDetails.component.dart';

class WorkoutDetailsPage extends StatefulWidget {
  final Workout workout;
  final bool isCreateMode;
  const WorkoutDetailsPage({
    super.key,
    required this.workout,
    required this.isCreateMode,
  });
  @override
  State<WorkoutDetailsPage> createState() => WorkoutDetailsPageState();
}

class WorkoutDetailsPageState extends State<WorkoutDetailsPage> {
  var workoutService = locator<WorkoutService>();
  var workNameController = TextEditingController();
  var workDescriptionController = TextEditingController();
  List<WorkSet> enabledSets = [];
  bool isEditModeOn = false;
  bool isNameEdit = false;
  Workout? workout;
  WorkSet? selectedSetForProgress;
  bool adjustFatigue = false;
  @override
  void initState() {
    super.initState();
    setUpUi();
  }

  setUpUi() async {
    workNameController.text = widget.workout.name;
    workDescriptionController.text = widget.workout.desc;
    if (widget.workout.sets.isNotEmpty) {
      selectedSetForProgress = widget.workout.sets[0];
    }
    workDescriptionController.addListener(() {
      if (!isEditModeOn) {
        setState(() {
          this.isEditModeOn = true;
        });
      }
    });
    if (widget.isCreateMode) {
      workout = await workoutService.addWorkout(widget.workout);
    } else {
      workout = widget.workout;
    }
    setEnabledSets();
    refreshState();
  }

  setEnabledSets() {
    enabledSets = [];
    for (var set in widget.workout.sets) {
      if (set.enabled) {
        enabledSets.add(set);
      }
    }
  }

  handleAddVolume() async {
    final vol = await showDialog<WorkoutVolume>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color.fromARGB(87, 90, 90, 90),
      builder: (_) => const AddVolumeDialog(),
    );

    if (vol == null) return;

    widget.workout.volumes.add(vol);

    await workoutService.updateWorkout(widget.workout);

    refreshState();
  }

  handleRemoveVolume(WorkoutVolume vol) async {
    widget.workout.volumes.remove(vol);
    await workoutService.updateWorkout(widget.workout);
    refreshState();
  }

  /// Opens the workout's settings (drop per set). They save onto the workout
  /// directly, so a rebuild on return picks up the change (e.g. in the
  /// progress chart).
  handleOpenSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkoutSettingsPage(workout: workout ?? widget.workout),
      ),
    );
    refreshState();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      child: Scaffold(
        appBar: AppBar(
          foregroundColor: TEXT_PRIMARY,
          backgroundColor: BACKGROUND,
          title: const Text('Workout Details'),
          scrolledUnderElevation: 0,
          actions: [
            if (workout != null)
              IconButton(
                tooltip: 'Workout settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: handleOpenSettings,
              ),
          ],
        ),
        body: Padding(
          padding: EdgeInsets.all(14.0.w),
          child: SingleChildScrollView(
            child: Column(
              children: [
                // header
                Container(
                  decoration: BoxDecoration(
                    color: SURFACE2,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(8.0.w),
                          child: isNameEdit
                              ? TextField(
                                  controller: workNameController,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 20.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      flex: 5,
                                      child: Text(
                                        workout?.name ?? '',
                                        softWrap: true,
                                        maxLines: 2,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 20.sp,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: TextButton(
                                        onPressed: () {
                                          this.isEditModeOn = true;
                                          this.isNameEdit = true;
                                          refreshState();
                                        },
                                        child: Icon(
                                          FontAwesomeIcons.penToSquare,
                                        ),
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
                // sets
                SetDetailsComponent(
                  workout: widget.workout,
                  onSetUpdated: (updated) {
                    handleSetUpdated();
                  },
                ),
                SizedBox(height: 20.h),
                // Volume
                Container(
                  decoration: BoxDecoration(
                    color: SURFACE2,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Column(
                    children: [
                      Container(
                        height: 50.h,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: BORDER_SECONDARY),
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12.r),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Volume",
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 15.sp,
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  handleAddVolume();
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: SURFACE,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4.r),
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  minimumSize: Size(30.w, 30.h),
                                ),
                                child: Icon(Icons.add, size: 20.w),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Column(
                        children: [
                          if (widget.workout.volumes.isEmpty) ...[
                            SizedBox(
                              height: 100.h,
                              width: double.infinity,
                              child: empty,
                            ),
                          ] else
                            ...widget.workout.volumes.map(
                              (vol) => Container(
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: BORDER_SECONDARY),
                                  ),
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(12.0.r),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(child: Text(vol.muscleName)),
                                      Expanded(
                                        child: Container(
                                          child: Center(
                                            child: Text(
                                              vol.volume.toStringAsFixed(1),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            TextButton(
                                              onPressed: () {
                                                handleRemoveVolume(vol);
                                              },
                                              style: ElevatedButton.styleFrom(
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        4.r,
                                                      ),
                                                ),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                                minimumSize: Size(30.w, 30.h),
                                              ),
                                              child: Icon(
                                                Icons.close,
                                                size: 20.w,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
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
                // Notes
                Container(
                  decoration: BoxDecoration(
                    color: SURFACE2,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 50.h,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: BORDER_SECONDARY),
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12.r),
                          child: Row(
                            children: [
                              Text(
                                "Workout Journal",
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 15.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.0.r,
                          vertical: 8.0.r,
                        ),
                        child: TextField(
                          controller: workDescriptionController,
                          minLines: 3,
                          maxLines: null,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: SURFACE,
                            hintText: "Add your notes about this workout",
                            border: OutlineInputBorder(
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 20.h),
                // Progress
                Container(
                  decoration: BoxDecoration(
                    color: SURFACE2,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: BORDER_SECONDARY),
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        // height: 60.h,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: 12.0.r,
                            horizontal: 12.r,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.max,
                                children: [
                                  Text(
                                    "Progress",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15.sp,
                                      color: TEXT_PRIMARY,
                                    ),
                                  ),
                                  if (selectedSetForProgress != null) ...[
                                    SizedBox(width: 8.w),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8.w,
                                        vertical: 3.h,
                                      ),
                                      decoration: BoxDecoration(
                                        color: PRIMARY.withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(
                                          6.r,
                                        ),
                                      ),
                                      child: Text(
                                        "Max ${selectedSetForProgress!.pr}",
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.sp,
                                          color: PRIMARY,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () => setState(() {
                                        adjustFatigue = !adjustFatigue;
                                      }),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 200,
                                        ),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 10.w,
                                          vertical: 6.h,
                                        ),
                                        decoration: BoxDecoration(
                                          color: adjustFatigue
                                              ? PRIMARY.withValues(alpha: 0.12)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            20.r,
                                          ),
                                          border: Border.all(
                                            color: adjustFatigue
                                                ? PRIMARY
                                                : BORDER_PRIMARY,
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              FontAwesomeIcons.fireFlameCurved,
                                              size: 11.sp,
                                              color: adjustFatigue
                                                  ? PRIMARY
                                                  : TEXT_SECONDARY,
                                            ),
                                            SizedBox(width: 6.w),
                                            Text(
                                              "Adjust Fatigue",
                                              style: TextStyle(
                                                fontSize: 12.sp,
                                                fontWeight: FontWeight.w600,
                                                color: adjustFatigue
                                                    ? PRIMARY
                                                    : TEXT_SECONDARY,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (selectedSetForProgress != null) ...[
                                SizedBox(height: 8.h),
                                AppSelect<WorkSet>(
                                  compact: true,
                                  value: selectedSetForProgress,
                                  hint: 'Select a set',
                                  // Sets can share a weight, so each one is
                                  // numbered in the order they're listed.
                                  items: [
                                    for (final (i, workSet)
                                        in widget.workout.sets.indexed)
                                      AppSelectItem(
                                        value: workSet,
                                        label:
                                            'Set ${i + 1} · ${_kg(workSet.value)} kg',
                                        subtitle: workSet.enabled
                                            ? 'Max ${workSet.pr} reps'
                                            : 'Max ${workSet.pr} reps · disabled',
                                        leading: _setNumberBadge(i + 1),
                                      ),
                                  ],
                                  onChanged: (WorkSet? newValue) {
                                    setState(() {
                                      selectedSetForProgress = newValue;
                                    });
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      
                      if (selectedSetForProgress != null &&
                          selectedSetForProgress!.history.isNotEmpty) ...[
                        Padding(
                          padding: EdgeInsets.fromLTRB(8.w, 18.h, 16.w, 6.h),
                          child: SizedBox(
                            height: 220.h,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                RotatedBox(
                                  quarterTurns: 3,
                                  child: Text(
                                    "Reps",
                                    style: TextStyle(
                                      color: TEXT_SECONDARY,
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 4.w),
                                Expanded(
                                  child: ProgressChart(
                                    isFatigueAdjusted: adjustFatigue,
                                    set: selectedSetForProgress!,
                                    workout: widget.workout,
                                    // Keyed by the set itself: sets can share
                                    // a weight, so a weight-based key let a
                                    // switch between them keep the old chart.
                                    // Other changes are picked up in
                                    // ProgressChart.didUpdateWidget.
                                    key: ObjectKey(selectedSetForProgress),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.only(bottom: 14.h),
                          child: Center(
                            child: Text(
                              "Attempts",
                              style: TextStyle(
                                color: TEXT_SECONDARY,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        SizedBox(height: 200.h, width: 200.w, child: empty),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "Not enough data!!",
                              style: TextStyle(color: TEXT_SECONDARY),
                            ),
                          ],
                        ),
                        SizedBox(height: 20.h),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 20.h),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          handleRemove();
                        },
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          backgroundColor: SURFACE,
                          foregroundColor: const Color.fromARGB(
                            148,
                            255,
                            91,
                            91,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4.r),
                            side: BorderSide(
                              color: const Color.fromARGB(148, 255, 91, 91),
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              FontAwesomeIcons.trash,
                              color: const Color.fromARGB(189, 255, 82, 82),
                              size: 12.w,
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              "Remove",
                              style: TextStyle(
                                color: const Color.fromARGB(189, 255, 82, 82),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: isEditModeOn
            ? Padding(
                padding: EdgeInsets.all(10.w),
                child: ElevatedButton(
                  onPressed: () {
                    handleUpdateWorkout();
                  },
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    backgroundColor: PRIMARY,
                  ),
                  child: Text("Update", style: TextStyle(color: TEXT_PRIMARY)),
                ),
              )
            : null,
      ),
    );
  }

  void handleSetUpdated() {
    // Keep the progress dropdown pointing at a set that still exists.
    final sets = widget.workout.sets;
    if (selectedSetForProgress == null ||
        !sets.contains(selectedSetForProgress)) {
      selectedSetForProgress = sets.isEmpty ? null : sets.first;
    }
    setEnabledSets();
    refreshState();
  }

  handleUpdateWorkout() async {
    final current = workout;
    if (current == null) return;
    final name = workNameController.text.trim();
    if (name.isNotEmpty) current.name = name;
    current.desc = workDescriptionController.text;
    try {
      await workoutService.updateWorkout(current);
    } catch (e) {
      showErrorToast(e);
      return;
    }
    workNameController.text = current.name;
    isEditModeOn = false;
    isNameEdit = false;
    refreshState();
  }

  handleRemove() async {
    bool remove = await showConfirmation(context) ?? false;
    if (!remove || !mounted) return;
    try {
      await workoutService.removeWorkout(workout ?? widget.workout);
    } catch (e) {
      showErrorToast(e);
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<bool?> showConfirmation(BuildContext context) async {
    return showDialog<bool>(
      barrierColor: const Color.fromARGB(87, 90, 90, 90),
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: SURFACE2,
          title: Text('Are you sure ?'),
          content: Text("All the data will be lost"),
          actions: [
            TextButton(
              style: ElevatedButton.styleFrom(
                elevation: 0,
                shadowColor: Colors.transparent,
              ),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('No'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                elevation: 0,
                shadowColor: Colors.transparent,
              ),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: Text('Yes'),
            ),
          ],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
        );
      },
    );
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  /// "60" for 60.0, "62.5" otherwise.
  static String _kg(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  Widget _setNumberBadge(int number) => Container(
    width: 22.w,
    height: 22.w,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: PRIMARY.withValues(alpha: 0.12),
      shape: BoxShape.circle,
    ),
    child: Text(
      '$number',
      style: TextStyle(
        fontSize: 11.sp,
        fontWeight: FontWeight.w700,
        color: PRIMARY,
      ),
    ),
  );
}
