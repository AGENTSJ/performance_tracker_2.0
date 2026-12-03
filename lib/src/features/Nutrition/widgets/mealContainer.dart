import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/features/Nutrition/pages/foodEntry.page.dart';
import 'package:performance_tracker/src/features/Nutrition/pages/mealTracker.dart';
import 'package:performance_tracker/src/features/Nutrition/widgets/foodAvatar.dart';
import 'package:performance_tracker/src/components/async.components.dart';

class MealContainer extends StatefulWidget {
  final Meal meal;
  final Day day;
  final ValueChanged onMealUpdated;

  const MealContainer({
    super.key,
    required this.meal,
    required this.day,
    required this.onMealUpdated,
  });

  @override
  State<MealContainer> createState() => _MealContainerState();
}

class _MealContainerState extends State<MealContainer>
    with AutomaticKeepAliveClientMixin {
  late double caloriesInMeal = 0;
  var dayService = locator<DayService>();
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    setCalories(false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Padding(
      padding: EdgeInsets.only(top: 8.0.h, bottom: 8.0.h),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.meal.mealName,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.sp),
              ),
              Row(
                children: [
                  Text("${caloriesInMeal.safe.round().toString()} Cal"),
                  SizedBox(width: 10.w),
                  TextButton(
                    onPressed: () {
                      handleNavigation();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PRIMARY,
                      foregroundColor: Colors.white,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: Size(5.w, 5.h),
                      padding: EdgeInsets.all(4.sp),
                    ),
                    child: Icon(Icons.add, size: 20.sp),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 10.h),
          if (widget.meal.foods.isEmpty) ...[
            Container(
              decoration: BoxDecoration(
                color: CONT_BACKGROUND,
                borderRadius: BorderRadius.all(Radius.circular(8.r)),
              ),
              width: double.infinity,
              constraints: BoxConstraints(minHeight: 90.h),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(FontAwesomeIcons.bowlRice, color: Colors.grey, size: 20.w),
                  SizedBox(height: 10.w),
                  Text(
                    "Track you meals for ${widget.meal.mealName}",
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: const Color.fromARGB(255, 124, 124, 124),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: CONT_BACKGROUND,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: Column(
                  children: [
                    for (var i = 0; i < widget.meal.foods.length; i++) ...[
                      _foodRow(widget.meal.foods[i]),
                      if (i < widget.meal.foods.length - 1)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: BORDER_SECONDARY,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// A compact row: initial avatar, name over amount, kcal, remove.
  Widget _foodRow(Food food) {
    final removing = _removing.contains(food);
    final qty = food.quantity.value.safe;
    final qtyText = qty >= 10 || qty == qty.roundToDouble()
        ? qty.round().toString()
        : qty.toStringAsFixed(1);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => handleFoodClick(food),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12.w, 8.h, 6.w, 8.h),
          child: Row(
            children: [
              FoodAvatar(name: food.name, size: 32),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                        color: TEXT_PRIMARY,
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      '$qtyText ${food.quantity.unit}',
                      style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                '${food.macros.calories.safe.round()} kcal',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: TEXT_PRIMARY,
                ),
              ),
              SizedBox(
                width: 36.w,
                height: 36.w,
                child: removing
                    ? Center(
                        child: SizedBox(
                          width: 13.w,
                          height: 13.w,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: PRIMARY,
                          ),
                        ),
                      )
                    : IconButton(
                        onPressed: () => removeFoodFromMeal(food),
                        tooltip: 'Remove',
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          FontAwesomeIcons.xmark,
                          size: 13.w,
                          color: TEXT_SECONDARY,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Foods whose removal is in flight (they show a spinner).
  final Set<Food> _removing = {};

  // The home page listens to DayService.changes and reloads after every
  // log, edit or removal, so these only refresh this meal's own total.

  /// True while a pushed page is open, so a quick second tap can't push
  /// the same page again.
  bool _navigating = false;

  handleNavigation() async {
    if (_navigating) return;
    _navigating = true;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              MealTrackerPage(meal: widget.meal, day: widget.day),
        ),
      );
    } finally {
      _navigating = false;
    }
    if (!mounted) return;
    setState(() {
      setCalories(false);
    });
  }

  Future<void> removeFoodFromMeal(Food food) async {
    setState(() => _removing.add(food));
    try {
      await dayService.removeLoggedFood(widget.meal, food);
    } catch (e) {
      showErrorToast(e);
    }
    if (!mounted) return;
    setState(() {
      _removing.remove(food);
      setCalories(false);
    });
  }

  setCalories(bool emit) {
    caloriesInMeal = 0;
    for (var food in widget.meal.foods) {
      caloriesInMeal += food.macros.calories;
    }
    if (emit) {
      widget.onMealUpdated(null);
    }
  }

  handleFoodClick(Food food) async {
    if (_navigating) return;
    _navigating = true;
    try {
      // Lets the tap ripple show before the page covers it.
      await Future.delayed(Duration(milliseconds: 150));
      if (!mounted) return;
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
    setState(() {
      setCalories(false);
    });
  }
}
