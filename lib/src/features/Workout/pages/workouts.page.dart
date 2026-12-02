import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';
import 'package:performance_tracker/src/features/Workout/pages/workoutDetails.page.dart';

class WorkoutsPage extends StatefulWidget {
  const WorkoutsPage({super.key});
  @override
  State<WorkoutsPage> createState() => _WorkoutsPageState();
}

class _WorkoutsPageState extends State<WorkoutsPage> {
  var routineService = locator<WorkoutService>();
  final _searchController = TextEditingController();
  List<Workout> workouts = [];
  bool isLoaded = false;
  Object? loadError;

  /// Narrows the list by name, on the device.
  String _query = '';

  @override
  void initState() {
    getAndSetWorkouts();
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Workout> get _visible {
    final q = _query.toLowerCase();
    if (q.isEmpty) return workouts;
    return workouts.where((w) => w.name.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BACKGROUND,
      appBar: AppBar(
        title: const Text('Workouts'),
        foregroundColor: TEXT_PRIMARY,
        backgroundColor: BACKGROUND,
        scrolledUnderElevation: 0,
      ),
      body: !isLoaded
          ? const LoadingPage()
          : loadError != null
          ? ErrorRetryView(
              error: loadError!,
              onRetry: () {
                setState(() => isLoaded = false);
                getAndSetWorkouts(refresh: true);
              },
            )
          : RefreshIndicator(
              color: PRIMARY,
              onRefresh: () => getAndSetWorkouts(refresh: true),
              child: _list(),
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: PRIMARY,
        foregroundColor: Colors.white,
        elevation: 2,
        onPressed: () {
          handleAddWorkout();
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New workout',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _list() {
    final visible = _visible;
    final custom = visible.where((w) => !w.isDefault).toList();
    final library = visible.where((w) => w.isDefault).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 96.h),
      children: [
        _searchField(),
        SizedBox(height: 16.h),
        if (workouts.isEmpty)
          _emptyState(
            icon: FontAwesomeIcons.dumbbell,
            title: 'No workouts yet',
            message: 'Tap "New workout" to create your first one.',
          )
        else if (visible.isEmpty)
          _emptyState(
            icon: Icons.search_off_rounded,
            title: 'No matches',
            message: 'No workout is named like "$_query".',
          )
        else ...[
          if (custom.isNotEmpty) ...[
            _sectionHeader('Your workouts', custom.length),
            ...custom.map(_tile),
            SizedBox(height: 14.h),
          ],
          if (library.isNotEmpty) ...[
            _sectionHeader('Library', library.length),
            ...library.map(_tile),
          ],
        ],
      ],
    );
  }

  Widget _searchField() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12.r),
      borderSide: BorderSide(color: BORDER_PRIMARY),
    );
    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _query = value.trim()),
      style: TextStyle(color: TEXT_PRIMARY, fontSize: 14.sp),
      decoration: InputDecoration(
        hintText: 'Search workouts',
        hintStyle: TextStyle(color: TEXT_TERTIARY, fontSize: 14.sp),
        prefixIcon: Icon(Icons.search_rounded, color: TEXT_SECONDARY),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                icon: Icon(
                  Icons.close_rounded,
                  color: TEXT_SECONDARY,
                  size: 20.sp,
                ),
              ),
        filled: true,
        fillColor: SURFACE2,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 12.h),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: PRIMARY, width: 1.4),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, int count) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h, left: 2.w),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              color: TEXT_PRIMARY,
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 1.h),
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
      ),
    );
  }

  Widget _tile(Workout work) {
    final muscles = work.volumes.map((v) => v.muscleName).toSet().toList();
    final sets = work.activeSetCount;
    return Padding(
      key: ValueKey(work.id),
      padding: EdgeInsets.only(bottom: 8.h),
      child: Material(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(12.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(12.r),
          onTap: () => handleOpenWorkout(work),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: BORDER_PRIMARY),
            ),
            child: Row(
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
                    FontAwesomeIcons.dumbbell,
                    color: PRIMARY,
                    size: 15.sp,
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
                          fontWeight: FontWeight.w600,
                          fontSize: 15.sp,
                          color: TEXT_PRIMARY,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        [
                          sets == 0
                              ? 'No active sets'
                              : '$sets active ${sets == 1 ? 'set' : 'sets'}',
                          if (muscles.isNotEmpty) muscles.join(', '),
                        ].join('  ·  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: TEXT_SECONDARY,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 6.w),
                Icon(
                  Icons.chevron_right_rounded,
                  color: TEXT_TERTIARY,
                  size: 22.sp,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Padding(
      padding: EdgeInsets.only(top: 80.h),
      child: Column(
        children: [
          Container(
            width: 64.r,
            height: 64.r,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: PRIMARY.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: PRIMARY, size: 24.sp),
          ),
          SizedBox(height: 14.h),
          Text(
            title,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.w600,
              color: TEXT_PRIMARY,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.sp, color: TEXT_SECONDARY),
          ),
        ],
      ),
    );
  }

  /// Opens a workout; reloads the list when it was removed there, otherwise
  /// redraws (its name and sets are updated in place).
  Future<void> handleOpenWorkout(Workout work) async {
    final removed = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            WorkoutDetailsPage(workout: work, isCreateMode: false),
      ),
    );
    if (removed == true) {
      await getAndSetWorkouts();
    } else {
      refreshState();
    }
  }

  handleAddWorkout() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WorkoutDetailsPage(
          workout: Workout(name: "New One", sets: [], desc: '', volumes: []),
          isCreateMode: true,
        ),
      ),
    );
    getAndSetWorkouts();
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  /// Shows the cached workouts (or reloads them with [refresh]). Custom
  /// workouts are listed first.
  Future<void> getAndSetWorkouts({bool refresh = false}) async {
    try {
      final all = await routineService.getAllWorkouts(refresh: refresh);
      workouts = [
        ...all.where((w) => !w.isDefault),
        ...all.where((w) => w.isDefault),
      ];
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    isLoaded = true;
    refreshState();
  }
}
