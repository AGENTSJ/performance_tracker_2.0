import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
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

  showRoutineNamePopUp() {
    return showDialog(
      context: context,
      builder: (context) {
        var nameController = TextEditingController();
        return AlertDialog(
          backgroundColor: SURFACE2,
          title: Text("Routine name", style: TextStyle(fontSize: 20)),
          content: TextField(
            controller: nameController,
            decoration: InputDecoration(
              hint: Text("Routine name"),
              border: OutlineInputBorder(
                gapPadding: 0,
                borderSide: BorderSide(color: PRIMARY),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text("Cancel"),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(nameController.text);
              },
              child: Text("Add"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Routines"), backgroundColor: BACKGROUND,scrolledUnderElevation: 0,foregroundColor: TEXT_PRIMARY,),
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
      child: Padding(
        padding: EdgeInsets.all(14.r),
        child: SingleChildScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              if (customRoutines.isNotEmpty) ...[
                Row(
                  children: [
                    Text(
                      "Your routines",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 16.sp,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
              ],
              Container(
                decoration: BoxDecoration(color: SURFACE2,borderRadius: BorderRadius.circular(8.r)),
                child: Column(
                  children: [
                    ...customRoutines.map(
                      (routine) => Padding(
                        padding: EdgeInsets.only(bottom: 0.0.r),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              handleShowRoutine(routine);
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: SURFACE2,
                                border: Border(
                                  bottom: BorderSide(color: BORDER_PRIMARY),
                                ),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: 25.h,
                                  horizontal: 15.r,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      size: 18.sp,
                                      FontAwesomeIcons.layerGroup,
                                      color: TEXT_SECONDARY,
                                    ),
                                    SizedBox(width: 20.w),
                                    Text(
                                      "${routine.name} (${routine.workoutsIds.length})",
                                      style: TextStyle(fontSize: 15.sp,fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 20.h),
              Row(
                children: [
                  Text(
                    "Previous workouts",
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16.sp,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: handleFilterSessions,
                    tooltip: 'Filter',
                    icon: Icon(
                      Icons.filter_list,
                      size: 22.sp,
                      color: sessionFilter == null ? TEXT_SECONDARY : PRIMARY,
                    ),
                  ),
                ],
              ),
              if (sessionFilter != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    label: Text(sessionFilterLabel(sessionFilter!)),
                    onPressed: handleFilterSessions,
                    onDeleted: () => applySessionFilter(null),
                    backgroundColor: SURFACE2,
                    side: BorderSide(color: PRIMARY),
                  ),
                ),
              SizedBox(height: 12.h),
              Container(
                decoration: BoxDecoration(
                  color: SURFACE2,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  children: [
                    ...routines.map(
                      (routine) => Material(
                        color: SURFACE2,
                        borderRadius: BorderRadius.circular(8.r),
                        child: InkWell(
                          onTap: () {
                            handleShowRoutine(routine);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: BORDER_PRIMARY),
                              ),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: 25.h,
                                horizontal: 15.r,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    size: 18.sp,
                                    FontAwesomeIcons.layerGroup,
                                    color: TEXT_SECONDARY,
                                  ),
                                  SizedBox(width: 20.w),
                                  Text(
                                    "${routine.name} (${routine.workoutsIds.length})",
                                    style: TextStyle(fontSize: 15.sp,fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (loadingSessions)
                Padding(
                  padding: EdgeInsets.all(16.r),
                  child: SizedBox(
                    width: 22.w,
                    height: 22.w,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: PRIMARY,
                    ),
                  ),
                )
              else if (hasMoreSessions)
                Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: TextButton(
                    onPressed: loadMoreSessions,
                    child: Text("Load more"),
                  ),
                )
              else if (routines.isEmpty)
                Padding(
                  padding: EdgeInsets.all(20.r),
                  child: Text(
                    sessionFilter == null
                        ? "No workouts yet"
                        : "No workouts in ${sessionFilterLabel(sessionFilter!)}",
                    style: TextStyle(color: TEXT_TERTIARY),
                  ),
                ),
              SizedBox(height: 70.h), // keeps "Load more" clear of the add button
            ],
          ),
        ),
      ),
      ),
      floatingActionButton: FloatingActionButton(
        elevation: 0,
        backgroundColor: PRIMARY,
        onPressed: () {
          handleAddRoutine();
        },
        child: Icon(Icons.add, color: TEXT_PRIMARY),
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
