import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Workout/widgets/sessionFilterDialog.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/routine.service.dart';
import 'package:performance_tracker/src/features/Workout/pages/routine.details.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class RoutinesPage extends StatefulWidget {
  const RoutinesPage({super.key});
  @override
  State<StatefulWidget> createState() => RoutinesPageState();
}

class RoutinesPageState extends State<RoutinesPage> {
  var routineService = locator<RoutineService>();

  /// Past sessions loaded so far (pages 1 to [sessionsPage]), newest first.
  List<Routine> routines = [];
  List<Routine> customRoutines = [];
  bool isLoaded = false;
  Object? loadError;

  /// Narrows the past sessions; null shows all of them.
  SessionFilter? sessionFilter;
  int sessionsPage = 1;
  bool hasMoreSessions = false;

  /// True while the session list is reloading for a new filter or loading
  /// its next page.
  bool loadingSessions = false;

  /// Bumped whenever the session list starts over (refresh or new filter), so
  /// a page that arrives late for the old list is dropped.
  int _sessionsLoadId = 0;

  @override
  void initState() {
    setRoutineUi();
    super.initState();
  }

  /// Loads custom routines and the first page of past sessions.
  Future<void> setRoutineUi() async {
    final loadId = ++_sessionsLoadId;
    try {
      final results = await Future.wait<Object>([
        routineService.getPastSessions(filter: sessionFilter),
        routineService.getAllCustomRoutines(refresh: true),
      ]);
      if (loadId != _sessionsLoadId) return;
      final sessions = results[0] as Paged<Routine>;
      routines = sessions.items;
      sessionsPage = sessions.page;
      hasMoreSessions = sessions.hasMore;
      customRoutines = results[1] as List<Routine>;
      loadError = null;
    } catch (e) {
      if (loadId != _sessionsLoadId) return;
      loadError = e;
    }
    loadingSessions = false;
    isLoaded = true;
    refreshState();
  }

  /// Shows the filter popup and reloads the past sessions with the choice.
  Future<void> handleFilterSessions() async {
    final picked = await showSessionFilterDialog(
      context,
      initial: sessionFilter,
    );
    if (picked == null) return;
    await applySessionFilter(picked);
  }

  /// Restarts the past sessions list from page 1 with [filter] (null for all).
  Future<void> applySessionFilter(SessionFilter? filter) async {
    final loadId = ++_sessionsLoadId;
    setState(() {
      sessionFilter = filter;
      loadingSessions = true;
    });
    try {
      final first = await routineService.getPastSessions(filter: filter);
      if (loadId != _sessionsLoadId) return;
      routines = first.items;
      sessionsPage = first.page;
      hasMoreSessions = first.hasMore;
    } catch (e) {
      if (loadId != _sessionsLoadId) return;
      routines = [];
      hasMoreSessions = false;
      showErrorToast(e);
    }
    loadingSessions = false;
    refreshState();
  }

  /// Appends the next page of past sessions.
  Future<void> loadMoreSessions() async {
    if (loadingSessions || !hasMoreSessions) return;
    final loadId = _sessionsLoadId;
    setState(() => loadingSessions = true);
    try {
      final next = await routineService.getPastSessions(
        filter: sessionFilter,
        page: sessionsPage + 1,
      );
      if (loadId != _sessionsLoadId) return;
      routines.addAll(next.items);
      sessionsPage = next.page;
      hasMoreSessions = next.hasMore;
    } catch (e) {
      if (loadId != _sessionsLoadId) return;
      showErrorToast(e);
    }
    loadingSessions = false;
    refreshState();
  }

  handleAddRoutine() async {
    String? name = await showRoutineNamePopUp();
    if (name == null || name.trim().isEmpty || !mounted) {
      return;
    }
    // A taken name comes back as a conflict, shown as a toast.
    final created = await runWithLoader(
      context,
      () => routineService.addRoutine(
        Routine(
          name: name.trim(),
          workoutsIds: [],
          createdAt: DateTime.now(),
          isCustom: true,
          desc: '',
        ),
      ),
    );
    if (created == null) return;
    await setRoutineUi();
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  Future<String?> showRoutineNamePopUp() {
    return showDialog<String>(
      context: context,
      builder: (context) => const _RoutineNameDialog(),
    );
  }

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BACKGROUND,
      appBar: AppBar(
        title: const Text("Routines"),
        backgroundColor: BACKGROUND,
        scrolledUnderElevation: 0,
        foregroundColor: TEXT_PRIMARY,
      ),
      body: !isLoaded
          ? const LoadingPage()
          : loadError != null
          ? ErrorRetryView(
              error: loadError!,
              onRetry: () {
                setState(() => isLoaded = false);
                setRoutineUi();
              },
            )
          : RefreshIndicator(
              color: PRIMARY,
              onRefresh: setRoutineUi,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 96.h),
                children: [
                  _sectionHeader(
                    'Your routines',
                    count: customRoutines.length,
                  ),
                  if (customRoutines.isEmpty)
                    _noRoutinesCard()
                  else
                    ...customRoutines.map(_routineTile),
                  SizedBox(height: 22.h),
                  _sectionHeader(
                    'Workout history',
                    trailing: _filterButton(),
                  ),
                  if (sessionFilter != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 8.h),
                        child: InputChip(
                          avatar: Icon(
                            Icons.event_rounded,
                            size: 16.sp,
                            color: PRIMARY,
                          ),
                          label: Text(
                            sessionFilterLabel(sessionFilter!),
                            style: TextStyle(
                              color: PRIMARY,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: handleFilterSessions,
                          onDeleted: () => applySessionFilter(null),
                          deleteIconColor: PRIMARY,
                          backgroundColor: PRIMARY.withValues(alpha: 0.10),
                          side: BorderSide(color: PRIMARY),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                        ),
                      ),
                    ),
                  ...routines.map(_sessionTile),
                  if (loadingSessions)
                    Padding(
                      padding: EdgeInsets.all(16.r),
                      child: Center(
                        child: SizedBox(
                          width: 22.w,
                          height: 22.w,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: PRIMARY,
                          ),
                        ),
                      ),
                    )
                  else if (hasMoreSessions)
                    Padding(
                      padding: EdgeInsets.only(top: 4.h),
                      child: Center(
                        child: OutlinedButton.icon(
                          onPressed: loadMoreSessions,
                          icon: Icon(Icons.expand_more_rounded, size: 18.sp),
                          label: const Text("Load more"),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PRIMARY,
                            side: BorderSide(color: BORDER_PRIMARY),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (routines.isEmpty)
                    _emptyHistory(),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        elevation: 2,
        backgroundColor: PRIMARY,
        foregroundColor: Colors.white,
        onPressed: () {
          handleAddRoutine();
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New routine',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, {int? count, Widget? trailing}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h, left: 2.w),
      child: SizedBox(
        height: 36.h,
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
            if (count != null && count > 0) ...[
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
            const Spacer(),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _filterButton() {
    final active = sessionFilter != null;
    return TextButton.icon(
      onPressed: handleFilterSessions,
      icon: Icon(Icons.tune_rounded, size: 16.sp),
      label: Text(
        'Filter',
        style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600),
      ),
      style: TextButton.styleFrom(
        foregroundColor: active ? PRIMARY : TEXT_SECONDARY,
        backgroundColor: active ? PRIMARY.withValues(alpha: 0.10) : null,
        padding: EdgeInsets.symmetric(horizontal: 10.w),
        minimumSize: Size(0, 32.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
          side: BorderSide(color: active ? PRIMARY : BORDER_PRIMARY),
        ),
      ),
    );
  }

  /// A rounded, bordered, tappable row shared by routines and sessions.
  Widget _card({
    required Key key,
    required Widget leading,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      key: key,
      padding: EdgeInsets.only(bottom: 8.h),
      child: Material(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(12.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(12.r),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: BORDER_PRIMARY),
            ),
            child: Row(
              children: [
                leading,
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                          color: TEXT_PRIMARY,
                        ),
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        subtitle,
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

  /// "3 workouts · Bench press, Squat, Rows"
  String _workoutSummary(Routine routine) {
    final count = routine.workoutsIds.length;
    final names = routine.workouts.map((w) => w.name).join(', ');
    return [
      count == 0 ? 'No workouts' : '$count ${count == 1 ? 'workout' : 'workouts'}',
      if (names.isNotEmpty) names,
    ].join('  ·  ');
  }

  Widget _routineTile(Routine routine) {
    return _card(
      key: ValueKey('routine-${routine.id}'),
      leading: Container(
        width: 42.r,
        height: 42.r,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PRIMARY.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Icon(FontAwesomeIcons.layerGroup, color: PRIMARY, size: 16.sp),
      ),
      title: routine.name,
      subtitle: _workoutSummary(routine),
      onTap: () => handleShowRoutine(routine),
    );
  }

  Widget _sessionTile(Routine session) {
    final date = session.createdAt;
    return _card(
      key: ValueKey('session-${session.dateKey ?? session.id}'),
      leading: Container(
        width: 42.r,
        height: 46.r,
        decoration: BoxDecoration(
          color: SURFACE,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: BORDER_PRIMARY),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              Months.values[date.month - 1].name.substring(0, 3).toUpperCase(),
              style: TextStyle(
                fontSize: 9.sp,
                fontWeight: FontWeight.w700,
                color: PRIMARY,
                letterSpacing: 0.5,
              ),
            ),
            Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
                height: 1.1,
                color: TEXT_PRIMARY,
              ),
            ),
          ],
        ),
      ),
      title: '${_weekdays[date.weekday - 1]}'
          '${date.year == DateTime.now().year ? '' : ', ${date.year}'}',
      subtitle: _workoutSummary(session),
      onTap: () => handleShowRoutine(session),
    );
  }

  Widget _noRoutinesCard() {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      child: Row(
        children: [
          Icon(FontAwesomeIcons.layerGroup, color: TEXT_TERTIARY, size: 18.sp),
          SizedBox(width: 14.w),
          Expanded(
            child: Text(
              'Group workouts you repeat into a routine, then add them to a '
              'day in one tap.',
              style: TextStyle(
                fontSize: 12.sp,
                color: TEXT_SECONDARY,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyHistory() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 30.h),
      child: Column(
        children: [
          Icon(Icons.event_busy_rounded, color: TEXT_TERTIARY, size: 36.sp),
          SizedBox(height: 10.h),
          Text(
            sessionFilter == null
                ? "No workouts yet"
                : "No workouts in ${sessionFilterLabel(sessionFilter!)}",
            style: TextStyle(color: TEXT_TERTIARY, fontSize: 13.sp),
          ),
        ],
      ),
    );
  }

  handleShowRoutine(Routine routine) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            RoutineDetails(routine: routine, isCreateMode: false),
      ),
    );
    await setRoutineUi();
  }
}

/// Asks for a new routine's name; pops with it, or null when cancelled.
class _RoutineNameDialog extends StatefulWidget {
  const _RoutineNameDialog();

  @override
  State<_RoutineNameDialog> createState() => _RoutineNameDialogState();
}

class _RoutineNameDialogState extends State<_RoutineNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _canAdd => _controller.text.trim().isNotEmpty;

  void _submit() {
    if (_canAdd) Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12.r),
      borderSide: BorderSide(color: BORDER_PRIMARY),
    );
    return AlertDialog(
      backgroundColor: SURFACE2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      title: Text(
        "New routine",
        style: TextStyle(
          fontSize: 18.sp,
          fontWeight: FontWeight.w700,
          color: TEXT_PRIMARY,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
        style: TextStyle(color: TEXT_PRIMARY, fontSize: 14.sp),
        decoration: InputDecoration(
          hintText: "e.g. Push day",
          hintStyle: TextStyle(color: TEXT_TERTIARY),
          filled: true,
          fillColor: SURFACE,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: PRIMARY, width: 1.4),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: _canAdd ? _submit : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: PRIMARY,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          child: const Text("Add"),
        ),
      ],
    );
  }
}
