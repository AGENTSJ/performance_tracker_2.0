import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/services/ai.service.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/src/features/Nutrition/services/foods.service.dart';
import 'package:performance_tracker/src/features/Nutrition/pages/foodEntry.page.dart';
import 'package:performance_tracker/src/features/Nutrition/widgets/foodDescriptionPopUp.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';

class MealTrackerPage extends StatefulWidget {
  final Meal meal;
  final Day day;
  const MealTrackerPage({super.key, required this.meal, required this.day});
  @override
  State<MealTrackerPage> createState() => _MealTrackerState();
}

class _MealTrackerState extends State<MealTrackerPage> {
  var dayService = locator<DayService>();
  TextEditingController foodNameControl = TextEditingController();
  var inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10.r),
    borderSide: BorderSide(color: PRIMARY, width: 1.w),
  );
  final foodService = locator<FoodService>();
  final ai = locator<AiService>();
  List<Food> suggestedFoods = [];
  List<Food> searchfoods = [];
  var showSearchRes = false;
  var showSuggested = true;

  bool loadingSuggestions = true;

  /// Suggested foods being logged right now (they show a spinner).
  final Set<Food> loggingSuggestions = {};

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    try {
      final suggestions = await foodService.suggestFoods(widget.meal, widget.day);
      suggestedFoods = suggestions
          .where((element) => !_isPresentInSelected(element))
          .toList();
    } catch (e) {
      showErrorToast(e);
    }
    loadingSuggestions = false;
    if (mounted) setState(() {});
  }

  bool _isPresentInSelected(Food food) {
    for (var selectedFood in widget.meal.foods) {
      if (food.id != null ? selectedFood.id == food.id : selectedFood.name == food.name) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: BACKGROUND,
      appBar: AppBar(
        title: Text(widget.meal.mealName, style: TextStyle(fontSize: 18.sp,color: TEXT_PRIMARY)),
        backgroundColor: BACKGROUND,
        foregroundColor: TEXT_PRIMARY,
        scrolledUnderElevation: 0,
      ),
      body: SingleChildScrollView(
        physics: AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: EdgeInsets.all(18.0.w),
          child: Column(
            children: [
              TextField(
                decoration: InputDecoration(
                  hintText: 'Food name',
                  focusedBorder: inputBorder,
                  border: inputBorder,
                  enabledBorder: inputBorder,
                ),
                controller: foodNameControl,
                onChanged: (str) {
                  handleSearchChange(str);
                },
              ),
              SizedBox(height: 10.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _personalFoodsChip(),
                  Material(
                  color: PRIMARY.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10.r),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10.r),
                    onTap: handleAICustomFood,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 8.h,
                      ),
                      child: ValueListenableBuilder(
                        valueListenable: foodService.aiFoodGenNotifier,
                        builder: (context, state, child) {
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              state.status == AiFoodGenStatus.generating ?
                                SpinKitThreeBounce(color: TEXT_PRIMARY, size: 14.sp) :
                                Icon(
                                  FontAwesomeIcons.wandSparkles,
                                  color: TEXT_PRIMARY,
                                  size: 14.w,
                                ),
                              SizedBox(width: 8.w),
                              Text(
                                'Create with AI',
                                style: TextStyle(
                                  color: TEXT_PRIMARY,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          );
                        }
                      ),
                    ),
                  ),
                ),
                ],
              ),
              if (showSearchRes) ...[
                // search
                SizedBox(height: 20.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      personalOnly ? 'Personal foods' : 'Search results',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: TEXT_SECONDARY,
                      ),
                    ),
                    IconButton(
                      onPressed: handleSearchClose,
                      icon: Icon(
                        Icons.close,
                        color: TEXT_SECONDARY,
                        size: 18.sp,
                      ),
                    ),
                  ],
                ),
                Container(
                  decoration: BoxDecoration(
                    color: SURFACE,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Column(
                    children: [
                      if (fetching) ...[
                        Padding(
                          padding: EdgeInsets.all(8.0.w),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 40.w,
                                height: 40.h,
                                child: SpinKitSpinningLines(
                                  size: 40.w,
                                  color: PRIMARY,
                                ),
                              ),
                              SizedBox(width: 30.w),
                              Text(
                                'Fetching....',
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ] else if (searchfoods.isEmpty) ...[
                        EmptyResultsWidget(
                          insideText:
                              personalOnly && foodNameControl.text.isEmpty
                              ? "You haven't created any foods yet"
                              : "No food with such name was found..",
                        ),
                      ] else
                        ...searchfoods.map(
                          (food) => Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                showAddFoodModal(food);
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
                                    horizontal: 8.0.w,
                                    vertical: 14.h,
                                  ),
                                  child: Row(children: [Text(food.name)]),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ] else ...[
                if (loadingSuggestions)
                  Padding(
                    padding: EdgeInsets.only(top: 24.h),
                    child: SpinKitThreeBounce(color: PRIMARY, size: 18.sp),
                  ),
                if (suggestedFoods.isNotEmpty)
                  Column(
                    // suggested
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 20.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Suggested',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: TEXT_SECONDARY,
                            ),
                          ),
                          if (showSuggested) ...[
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  showSuggested = false;
                                });
                              },
                              icon: Icon(
                                Icons.close,
                                color: TEXT_SECONDARY,
                                size: 18.sp,
                              ),
                            ),
                          ] else ...[
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  showSuggested = true;
                                });
                              },
                              icon: Icon(Icons.visibility, size: 18.w),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: 5.h),
                      Visibility(
                        visible: showSuggested && suggestedFoods.isNotEmpty,
                        child: Container(
                          decoration: BoxDecoration(
                            color: SURFACE2,
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Column(
                            children: [
                              ...suggestedFoods.map(
                                (food) => Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () {
                                      handleSelectSuggestedFood(food);
                                    },
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: SURFACE2,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: BORDER_PRIMARY,
                                          ),
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          8.r,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8.0.w,
                                          vertical: 14.h,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(child: Text(food.name)),
                                            if (loggingSuggestions.contains(food))
                                              SizedBox(
                                                width: 16.w,
                                                height: 16.w,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: PRIMARY,
                                                ),
                                              )
                                            else
                                              Icon(Icons.add, size: 18.sp, color: TEXT_SECONDARY),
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
                      ),
                    ],
                  ),
                SizedBox(height: 5.h),
                Padding(
                  padding: EdgeInsets.only(top: 8.0.h, bottom: 8.0.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Selected',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: TEXT_SECONDARY,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 5.h),
                Container(
                  decoration: BoxDecoration(
                    color: SURFACE,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Column(
                    children: [
                      if (widget.meal.foods.isNotEmpty)
                        ...widget.meal.foods.map(
                          (food) => Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                showAddFoodModalUpdateMode(food);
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
                                    horizontal: 8.0.w,
                                    vertical: 14.h,
                                  ),
                                  child: Row(children: [Text(food.name)]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (widget.meal.foods.isEmpty) ...[
                        EmptyResultsWidget(insideText: "No foods are selected"),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    foodNameControl.dispose();
    super.dispose();
  }

  handleSearchClose() {
    // Closing the results also turns the filter off, or an empty search
    // would keep listing personal foods.
    _searchId++;
    setState(() {
      showSearchRes = false;
      personalOnly = false;
    });
  }

  /// Only foods the user created are searched (and, with no search text,
  /// all of them are listed).
  bool personalOnly = false;

  void togglePersonalOnly() {
    personalOnly = !personalOnly;
    handleSearchChange(foodNameControl.text);
  }

  Widget _personalFoodsChip() {
    final on = personalOnly;
    return Material(
      color: on ? PRIMARY.withValues(alpha: 0.14) : Colors.transparent,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: togglePersonalOnly,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: on ? PRIMARY : BORDER_PRIMARY),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                on ? Icons.check_rounded : Icons.person_outline_rounded,
                size: 15.sp,
                color: on ? PRIMARY : TEXT_SECONDARY,
              ),
              SizedBox(width: 6.w),
              Text(
                'Personal Foods',
                style: TextStyle(
                  color: on ? PRIMARY : TEXT_SECONDARY,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.sp,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool fetching = false;

  /// Bumped on every keystroke so only the latest search's results show.
  int _searchId = 0;

  handleSearchChange(String str) async {
    final searchId = ++_searchId;
    showSearchRes = foodNameControl.text.isNotEmpty || personalOnly;
    searchfoods = [];
    fetching = true;
    setState(() {});
    if (!showSearchRes) {
      return;
    }
    // Wait for typing to pause before asking the server.
    await Future.delayed(const Duration(milliseconds: 300));
    if (searchId != _searchId) return;
    List<Food> results = [];
    try {
      results = await foodService.searchFood(str, personalOnly: personalOnly);
    } catch (e) {
      if (searchId == _searchId) showErrorToast(e);
    }
    if (searchId != _searchId || !mounted) return;
    searchfoods = results;
    fetching = false;
    setState(() {});
  }

  /// True while a FoodEntryPage is open, so a quick second tap can't push
  /// it again.
  bool _navigating = false;

  /// Opens the entry page for a catalog [food]; it logs the food itself.
  showAddFoodModal(Food food) async {
    if (_navigating) return;
    _navigating = true;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FoodEntryPage(
            food: food.clone(),
            isCreateMode: true,
            meal: widget.meal,
            day: widget.day,
          ),
        ),
      );
    } finally {
      _navigating = false;
    }
    if (!mounted) return;
    _resetSearch();
  }

  /// Clears the search text; with the Personal Foods filter on, the list of
  /// personal foods shows again.
  void _resetSearch() {
    foodNameControl.text = '';
    if (personalOnly) {
      handleSearchChange('');
      return;
    }
    _searchId++;
    showSearchRes = false;
    searchfoods = [];
    setState(() {});
  }

  /// Logs a suggested food straight away, in the amount last logged in this
  /// meal (100 g for a catalog suggestion).
  handleSelectSuggestedFood(Food food) async {
    if (loggingSuggestions.contains(food)) return;
    setState(() => loggingSuggestions.add(food));
    try {
      await dayService.logFood(widget.day, widget.meal, food.clone());
      suggestedFoods.remove(food);
    } catch (e) {
      showErrorToast(e);
    }
    if (!mounted) return;
    setState(() => loggingSuggestions.remove(food));
  }

  showAddFoodModalUpdateMode(Food food) async {
    if (_navigating) return;
    _navigating = true;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FoodEntryPage(
            food: food,
            isCreateMode: false,
            meal: widget.meal,
            day: widget.day,
          ),
        ),
      );
    } finally {
      _navigating = false;
    }
    if (!mounted) return;
    setState(() {});
  }

  /// Generates a food with AI (saved to the catalog by FoodService), then
  /// logs the amount picked in the popup.
  handleAICustomFood() async {
    var returnedFood = await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) =>
          FoodDescriptionPopUp(initialName: foodNameControl.text),
    );
    if (returnedFood is! Food || !mounted) return;
    final logged = await runWithLoader(
      context,
      () => dayService.logFood(widget.day, widget.meal, returnedFood),
    );
    if (!mounted) return;
    if (logged != null) {
      _resetSearch();
    } else {
      setState(() {});
    }
  }
}

class EmptyResultsWidget extends StatelessWidget {
  final String insideText;
  const EmptyResultsWidget({super.key, required this.insideText});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 200.h,
      decoration: BoxDecoration(
        color: BACKGROUND,
        borderRadius: BorderRadius.circular(5.r),
      ),
      child: Padding(
        padding: EdgeInsets.all(8.0.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(height: 100.h, width: 100.w, child: empty),
            SizedBox(height: 10.h),
            Text(insideText, style: TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
