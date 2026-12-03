import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/src/features/Workout/widgets/selectWorkout.dart';
import 'package:performance_tracker/src/features/Workout/pages/workoutDetails.page.dart';

class RoutineDetails extends StatefulWidget {
  final Routine routine;
  final bool isCreateMode;
  const RoutineDetails({
    super.key,
    required this.routine,
    required this.isCreateMode,
  });
  @override
  State<RoutineDetails> createState() => RoutineDetailsState();
}

class RoutineDetailsState extends State<RoutineDetails> {
  var routineService = locator<RoutineService>();
  var routineNameController = TextEditingController();
  var routineDescriptionController = TextEditingController();
  bool isEditModeOn = false;
  bool isNameEdit = false;
  Routine? routine;
  List<Workout> workouts = [];
  List<WorkoutVolume> volumes = [];
  @override
  void initState() {
    routineDescriptionController.text = widget.routine.desc;
    routineDescriptionController.addListener(() {
      if (!isEditModeOn) {
        setState(() {
          this.isEditModeOn = true;
        });
      }
    });
    setRoutineUi(widget.isCreateMode);
    super.initState();
  }

  /// The routine shown (the created one in create mode).
  Routine get r => routine ?? widget.routine;

  /// Custom routines can be renamed; a day's routine is named by its date.
  bool get isCustom => r.isCustom;

  /// The date of a day routine.
  DateTime get _sessionDate {
    final key = r.dateKey;
    return (key == null ? null : DateTime.tryParse(key)) ?? r.createdAt;
  }

  Future<void> setRoutineUi(bool isCreateMode) async {
    routineNameController.text = widget.routine.name;
    if (isCreateMode) {
      final routineKey = await routineService.addRoutine(widget.routine);
      routine = routineKey == -1
          ? widget.routine
          : await routineService.getRoutineById(routineKey);
    } else {
      routine = widget.routine;
    }
    workouts = await routineService.getRoutinesWorkouts(routine!);
    setVolumes();
    refreshState();
  }

  /// Saves the routine with [workouts] in their current order.
  Future<void> _saveWorkouts() async {
    final current = routine!;
    current.workoutsIds = [for (final work in workouts) work.key as int];
    await routineService.updateRoutine(current);
  }

  setVolumes() {
    volumes = [];
    for (var work in workouts) {
      for (var vol in work.volumes) {
        var presentVol = getVolumeByName(vol.muscleName);
        if (presentVol == null) {
          vol = WorkoutVolume(muscleName: vol.muscleName, volume: vol.volume);
          vol.volume =
              vol.volume * work.sets.where((set) => set.enabled).length;
          volumes.add(vol);
        } else {
          presentVol.volume +=
              vol.volume * work.sets.where((set) => set.enabled).length;
        }
      }
    }
  }

  WorkoutVolume? getVolumeByName(String name) {
    for (var vol in volumes) {
      if (vol.muscleName == name) {
        return vol;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        foregroundColor: TEXT_PRIMARY,
        backgroundColor: BACKGROUND,
        title: const Text('Routine Details'),
        scrolledUnderElevation: 0,
      ),
      body: routine == null
          ? const LoadingPage()
          : ListView(
              padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 24.h),
              children: [
                _headerCard(),
                SizedBox(height: 16.h),
                _section(
                  title: 'Workouts',
                  count: workouts.length,
                  trailing: TextButton.icon(
                    onPressed: () {
                      handleAddRoutine();
                    },
                    icon: Icon(Icons.add_rounded, size: 18.sp),
                    label: Text(
                      'Add',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: PRIMARY,
                      backgroundColor: PRIMARY.withValues(alpha: 0.10),
                      padding: EdgeInsets.symmetric(horizontal: 10.w),
                      minimumSize: Size(0, 32.h),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                    ),
                  ),
                  child: workouts.isEmpty
                      ? _emptyRow(
                          FontAwesomeIcons.dumbbell,
                          'No workouts yet · tap Add to pick some',
                        )
                      : ReorderableListView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            for (final (i, work) in workouts.indexed)
                              _workoutRow(work, i),
                          ],
                          onReorder: handleReorder,
                        ),
                ),
                SizedBox(height: 16.h),
                _section(
                  title: 'Volume',
                  subtitle: 'Sets per muscle from the active sets',
                  child: volumes.isEmpty
                      ? _emptyRow(
                          Icons.bar_chart_rounded,
                          'Add workouts with volume to see it here',
                        )
                      : _volumeBars(),
                ),
                SizedBox(height: 16.h),
                _section(
                  title: 'Description',
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
                    child: TextField(
                      controller: routineDescriptionController,
                      minLines: 3,
                      maxLines: null,
                      style: TextStyle(fontSize: 14.sp, color: TEXT_PRIMARY),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: SURFACE,
                        hintText: "Add some notes about this routine",
                        hintStyle: TextStyle(color: TEXT_TERTIARY),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 24.h),
                OutlinedButton.icon(
                  onPressed: () {
                    handleRemove();
                  },
                  icon: Icon(FontAwesomeIcons.trash, size: 12.sp),
                  label: const Text("Delete routine"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ACCENT,
                    side: BorderSide(color: ACCENT.withValues(alpha: 0.6)),
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: isEditModeOn && routine != null
          ? SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 10.h),
                child: ElevatedButton(
                  onPressed: () {
                    handleUpdateRoutine();
                  },
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: 13.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    backgroundColor: PRIMARY,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text(
                    "Save changes",
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  int get _activeSetCount =>
      workouts.fold(0, (sum, w) => sum + w.sets.where((s) => s.enabled).length);

  Widget _headerCard() {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42.r,
                height: 42.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PRIMARY.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Icon(
                  isCustom
                      ? FontAwesomeIcons.layerGroup
                      : FontAwesomeIcons.calendarDay,
                  color: PRIMARY,
                  size: 16.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: isNameEdit
                    ? TextField(
                        controller: routineNameController,
                        autofocus: true,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w600,
                          color: TEXT_PRIMARY,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Routine name',
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: BORDER_PRIMARY),
                          ),
                          focusedBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: PRIMARY),
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            routine?.name ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18.sp,
                              color: TEXT_PRIMARY,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            isCustom
                                ? 'Custom routine'
                                : MaterialLocalizations.of(
                                    context,
                                  ).formatFullDate(_sessionDate),
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: TEXT_SECONDARY,
                            ),
                          ),
                        ],
                      ),
              ),
              if (isCustom && !isNameEdit)
                IconButton(
                  tooltip: 'Rename',
                  onPressed: () {
                    isEditModeOn = true;
                    isNameEdit = true;
                    refreshState();
                  },
                  icon: Icon(
                    FontAwesomeIcons.penToSquare,
                    size: 16.sp,
                    color: TEXT_SECONDARY,
                  ),
                ),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              _statChip(
                FontAwesomeIcons.dumbbell,
                '${workouts.length} ${workouts.length == 1 ? 'workout' : 'workouts'}',
              ),
              SizedBox(width: 8.w),
              _statChip(
                Icons.repeat_rounded,
                '$_activeSetCount active ${_activeSetCount == 1 ? 'set' : 'sets'}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip(IconData icon, String label) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: SURFACE,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.sp, color: PRIMARY),
          SizedBox(width: 6.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: TEXT_PRIMARY,
            ),
          ),
        ],
      ),
    );
  }

  /// A titled card.
  Widget _section({
    required String title,
    required Widget child,
    String? subtitle,
    int? count,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14.w, 12.h, 10.w, 10.h),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w700,
                              color: TEXT_PRIMARY,
                            ),
                          ),
                          if (count != null && count > 0) ...[
                            SizedBox(width: 8.w),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 7.w,
                                vertical: 1.h,
                              ),
                              decoration: BoxDecoration(
                                color: PRIMARY.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20.r),
                              ),
                              child: Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w700,
                                  color: PRIMARY,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (subtitle != null) ...[
                        SizedBox(height: 2.h),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: TEXT_SECONDARY,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }

  Widget _emptyRow(IconData icon, String text) {
    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 18.h),
      child: Row(
        children: [
          Icon(icon, size: 16.sp, color: TEXT_TERTIARY),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.sp, color: TEXT_TERTIARY),
            ),
          ),
        ],
      ),
    );
  }

  Widget _workoutRow(Workout work, int index) {
    final sets = work.sets.where((s) => s.enabled).length;
    return Material(
      key: ValueKey(work.key),
      color: SURFACE2,
      child: InkWell(
        onTap: () {
          handleGoToWorkOutDetails(work);
        },
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: BORDER_SECONDARY)),
          ),
          padding: EdgeInsets.fromLTRB(14.w, 10.h, 6.w, 10.h),
          child: Row(
            children: [
              Container(
                width: 26.r,
                height: 26.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PRIMARY.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w700,
                    color: PRIMARY,
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      work.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: TEXT_PRIMARY,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      sets == 0
                          ? 'No active sets'
                          : '$sets active ${sets == 1 ? 'set' : 'sets'}',
                      style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.drag_indicator_rounded,
                size: 18.sp,
                color: TEXT_TERTIARY,
              ),
              IconButton(
                tooltip: 'Remove from routine',
                onPressed: () {
                  handleRemoveWorkout(work);
                },
                icon: Icon(
                  Icons.close_rounded,
                  size: 18.sp,
                  color: TEXT_SECONDARY,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _volumeBars() {
    final maxVolume = volumes.fold<double>(
      0,
      (m, v) => v.volume > m ? v.volume : m,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 0, 14.w, 14.h),
      child: Column(
        children: [
          for (final vol in volumes)
            Padding(
              padding: EdgeInsets.only(bottom: 10.h),
              child: Row(
                children: [
                  SizedBox(
                    width: 90.w,
                    child: Text(
                      vol.muscleName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.sp, color: TEXT_PRIMARY),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6.r),
                      child: LinearProgressIndicator(
                        value: maxVolume <= 0 ? 0 : vol.volume / maxVolume,
                        minHeight: 8.h,
                        backgroundColor: SURFACE,
                        color: PRIMARY,
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  SizedBox(
                    width: 36.w,
                    child: Text(
                      vol.volume.toStringAsFixed(1),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                        color: TEXT_PRIMARY,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void handleSetUpdated() {
    refreshState();
  }

  handleGoToWorkOutDetails(Workout workout) async {
    var removed = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            WorkoutDetailsPage(workout: workout, isCreateMode: false),
      ),
    );
    if (removed == true) {
      workouts.remove(workout);
      await _saveWorkouts();
    }
    setVolumes();
    refreshState();
  }

  Future<void> handleReorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    var work = workouts.removeAt(oldIndex);
    workouts.insert(newIndex, work);
    refreshState();
    try {
      await _saveWorkouts();
    } catch (e) {
      showErrorToast(e);
    }
  }

  handleUpdateRoutine() async {
    final current = routine;
    if (current == null) return;
    final name = routineNameController.text.trim();
    if (isCustom && name.isEmpty) {
      showErrorToast('Name the routine');
      return;
    }
    if (isCustom) current.name = name;
    current.desc = routineDescriptionController.text;
    try {
      await routineService.updateRoutine(current);
    } catch (e) {
      showErrorToast(e);
      return;
    }
    isEditModeOn = false;
    isNameEdit = false;
    refreshState();
  }

  handleRemove() async {
    bool remove = await showConfirmation(context) ?? false;
    if (!remove || !mounted) return;
    try {
      await routineService.removeRoutine(routine!);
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

  handleAddRoutine() async {
    final selected = List<Workout>.of(workouts);
    await showWorkoutPickerSheet(context, selectedWorkouts: selected);
    if (!mounted) return;
    final present = workouts.map((w) => w.key).toSet();
    final added = [
      for (final w in selected)
        if (present.add(w.key)) w,
    ];
    if (added.isEmpty) return;
    workouts.addAll(added);
    await _saveWorkouts();
    setVolumes();
    refreshState();
  }

  handleRemoveWorkout(Workout work) async {
    workouts.remove(work);
    await _saveWorkouts();
    setVolumes();
    refreshState();
  }
}
