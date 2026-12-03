import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/core/services/avatar.service.dart';
import 'package:performance_tracker/src/features/Nutrition/services/comments.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/src/features/Nutrition/widgets/mealContainer.dart';
import 'package:performance_tracker/src/features/Nutrition/pages/nutritionAnalysis.page.dart';
import 'package:performance_tracker/src/features/Nutrition/widgets/greetingWidgets.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class NutritionModule extends StatefulWidget {
  const NutritionModule({super.key});
  @override
  State<StatefulWidget> createState() => NutritionModuleState();
}

class NutritionModuleState extends State<NutritionModule> {
  final dayService = locator<DayService>();
  final commentService = locator<CommentsService>();
  final avatarService = locator<AvatarService>();
  final goalService = locator<UserGoalsService>();
  final userService = locator<UserService>();
  Day? currentDay;
  User? user;
  late MacroNutrients daysMacro;
  double maintenance = 0;
  String dayMarker = '';
  bool showDateSelector = false;
  bool showWholeGreetings = false;
  bool isHomePageLoading = false;
  Object? loadError;
  DateTime selectedDate = DateTime.now();

  /// Bumped on every load, so a slow response for an earlier date can't
  /// overwrite a newer one.
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    dayService.changes.addListener(_onDayChanged);
    _setHomePage(DateTime.now());
  }

  @override
  void dispose() {
    dayService.changes.removeListener(_onDayChanged);
    super.dispose();
  }

  /// Food was logged, edited or removed somewhere: reload without a spinner.
  void _onDayChanged() {
    _setHomePage(selectedDate, refresh: true, silent: true);
  }

  Future<void> _setHomePage(
    DateTime date, {
    bool refresh = false,
    bool silent = false,
  }) async {
    final loadId = ++_loadId;
    selectedDate = date;
    if (!silent) {
      isHomePageLoading = true;
      loadError = null;
      refreshState();
    }
    try {
      final results = await Future.wait([
        dayService.getDayDataByDate(date),
        userService.getUserData(),
      ]);
      if (loadId != _loadId) return;
      currentDay = results[0] as Day;
      user = results[1] as User;
      loadError = null;
      _setCurrentDayMarker();
      setCaloriesInDay();
    } catch (e) {
      if (loadId != _loadId) return;
      if (silent && currentDay != null) {
        showErrorToast(e);
      } else {
        loadError = e;
      }
    }
    isHomePageLoading = false;
    if (!refresh && !silent) {
      await Future.delayed(Duration(milliseconds: WAITING_PERIOD_PAGE_SWITCH_MS));
    }
    if (loadId != _loadId) return;
    showDateSelector = false;
    refreshState();
  }

  void refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  handleGreetingContainerChange() {
    showWholeGreetings = !showWholeGreetings;
    refreshState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        foregroundColor: TEXT_PRIMARY,
        scrolledUnderElevation:0,
        title: Row(
          children: [
            Text(
              dayMarker,
              style: TextStyle(
                fontSize: 19.sp,
                fontWeight: FontWeight.w500,
                color: TEXT_PRIMARY,
              ),
            ),
            TextButton(
              onPressed: () {
                handleDatePickerEnable();
              },
              onLongPress: () async {
                handleDatePickerEnable();
              },
              child: Icon(Icons.arrow_drop_down, size: 30.w, color: TEXT_PRIMARY),
            ),
          ],
        ),
        backgroundColor: BACKGROUND,
        shape: ContinuousRectangleBorder(),
      ),
      body: isHomePageLoading
          ? LoadingPage()
          : (loadError != null || currentDay == null)
          ? ErrorRetryView(
              error: loadError ?? 'Not loaded',
              onRetry: () => _setHomePage(selectedDate),
            )
          : RefreshIndicator(
              onRefresh: () async {
                await _setHomePage(selectedDate, refresh: true, silent: true);
              },
              child: Stack(
                children: [
                  if (currentDay != null) ...[
                    Padding(
                      padding: EdgeInsets.all(14.0.w),
                      child: ListView(
                        physics: AlwaysScrollableScrollPhysics(),
                        scrollDirection: Axis.vertical,
                        children: [
                          // Greetings
                          GreetingsWidget(
                            day: currentDay,
                          ),
                          SizedBox(height: 20.h),
                          // Total calories
                          Container(
                            decoration: BoxDecoration(
                              color: CONT_BACKGROUND,
                              borderRadius: BorderRadius.all(
                                Radius.circular(8.r),
                              ),
                            ),
                            width: double.infinity,
                            constraints: BoxConstraints(minHeight: 110.h),
                            child: Padding(
                              padding: EdgeInsets.only(
                                left: 20.w,
                                right: 20.w,
                                top: 8.h,
                                bottom: 8.h,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: PRIMARY,
                                        width: 2.w,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.all(8.0.w),
                                      child: Icon(
                                        Icons.restaurant_menu_sharp,
                                        color: PRIMARY,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    "${daysMacro.calories.safe.round()} of ${maintenance.safe.round()} Cal",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16.sp,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  IconButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: SURFACE
                                    ),
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              NutritionAnalysisPage(
                                                day: currentDay!,
                                              ),
                                        ),
                                      );
                                    },
                                    icon: Icon(
                                      Icons.bar_chart_outlined,
                                      color: PRIMARY,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: 20.h),
                          ...currentDay!.meals.map(
                            (meal) => MealContainer(
                              key: ValueKey(
                                "$dayMarker ${meal.calories} ${meal.mealName}",
                              ),
                              meal: meal,
                              day: currentDay!,
                              onMealUpdated: (value) {
                                _setHomePage(
                                  currentDay!.dayTime,
                                  refresh: true,
                                  silent: true,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  handleDatePickerEnable() async {
    var pickedDate = await showDatePicker(
      context: context,
      initialDate: currentDay?.dayTime ?? selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(Duration(days: 7)),
    );
    if (pickedDate != null) {
      handleDateChange(pickedDate);
    }
  }

  _setCurrentDayMarker() {
    var currentDateMarker = dayService.getDateString(currentDay!.dayTime);
    if (dayService.getDateString(DateTime.now()) == currentDateMarker) {
      dayMarker = 'Today';
    } else {
      dayMarker = currentDateMarker;
    }
  }

  toggleDateSelector() {
    showDateSelector = !showDateSelector;
    refreshState();
  }

  handleDateChange(DateTime value) async {
    _setHomePage(value);
  }

  setCaloriesInDay() {
    daysMacro = dayService.getDaysCalories(currentDay!);
    if (user != null) {
      maintenance = dayService.getMaintenanceCalories(currentDay!, user!);
    }
  }
}
