import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';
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
  List<Routine> routines = [];
  List<Routine> customRoutines = [];
  List<Routine> sortedRoutines = [];
  bool isLoaded = false;
  Object? loadError;
  @override
  void initState() {
    setRoutineUi();
    super.initState();
  }

  /// Loads custom routines and the sessions of the last 30 days.
  Future<void> setRoutineUi() async {
    try {
      final results = await Future.wait([
        routineService.getAllAutoRoutines(),
        routineService.getAllCustomRoutines(refresh: true),
      ]);
      routines = results[0]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      customRoutines = results[1];
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    isLoaded = true;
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
                ],
              ),
              SizedBox(height: 20.h),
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
              if (routines.isEmpty)
                Padding(
                  padding: EdgeInsets.all(20.r),
                  child: Text(
                    "No workouts in the last 30 days",
                    style: TextStyle(color: TEXT_TERTIARY),
                  ),
                ),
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
