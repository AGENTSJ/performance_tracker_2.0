import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Nutrition/widgets/microNutrientList.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';

/// Pick how much of a food was eaten. In create mode "Add To Meal" logs it
/// in [meal] of [day]; in update mode (a logged food) "Update Food" saves the
/// new quantity and the delete action removes it from the meal.
class FoodEntryPage extends StatefulWidget {
  final Food food;
  final bool isCreateMode;
  final Meal? meal;
  final Day? day;
  const FoodEntryPage({
    super.key,
    required this.food,
    required this.isCreateMode,
    this.meal,
    this.day,
  });
  @override
  State<StatefulWidget> createState() => _FoodEntryPageState();
}

class _FoodEntryPageState extends State<FoodEntryPage> {
  var caloriesController = TextEditingController();
  Food? standard;
  var commonService = locator<CommonService>();
  var dayService = locator<DayService>();
  bool allowMicroScroll = false;

  /// The food being edited. In update mode a copy of the logged food, so
  /// leaving without saving changes nothing.
  late final Food food = widget.isCreateMode
      ? widget.food
      : (widget.food.clone()..loggedFoodId = widget.food.loggedFoodId);

  @override
  void initState() {
    super.initState();
    caloriesController.text = food.quantity.value.round().toString();
    standard = getStandardFood(food);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: BACKGROUND,
        scrolledUnderElevation: 0,
        foregroundColor: TEXT_PRIMARY,
        actions: [
          if (!widget.isCreateMode && widget.meal != null)
            IconButton(
              tooltip: 'Remove from meal',
              onPressed: removeFood,
              icon: Icon(Icons.delete_outline, color: TEXT_SECONDARY),
            ),
        ],
      ),
      body: Container(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: CONT_BACKGROUND,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  width: double.infinity,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Container(
                          height: 130,
                          child: Stack(
                            children: [
                              // if(food.imageUrl==null) ...[ // when image looks good
                              Container(
                                decoration: BoxDecoration(
                                  image: DecorationImage(
                                    image: AssetImage(
                                      'assets/food-template2.png',
                                    ),
                                    fit: BoxFit.fitWidth,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                width: double.infinity,
                                height: double.infinity,
                              ),
                              Positioned(
                                bottom: 0,
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Text(
                                    food.name,
                                    style: TextStyle(
                                      color: CONT_BACKGROUND,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 10),
                        SizedBox(
                          height: 40,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    children: [
                                      SizedBox(
                                        width: 100,
                                        child: Center(
                                          child: Row(
                                            children: [
                                              Text(
                                                'Measure :',
                                                style: TextStyle(
                                                  color: TEXT_PRIMARY,
                                                ),
                                              ),
                                              SizedBox(width: 10),
                                              Text(
                                                food.quantity.unit,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 80,
                                        height: 35,
                                        decoration: BoxDecoration(
                                          color: TEXT_SECONDARY,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: TextField(
                                          textAlignVertical:
                                              TextAlignVertical.center,
                                          textAlign: TextAlign.center,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: <TextInputFormatter>[
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          decoration: InputDecoration(
                                            filled: true,
                                            fillColor: const Color.fromARGB(
                                              255,
                                              172,
                                              172,
                                              172,
                                            ),
                                            border: OutlineInputBorder(
                                              borderSide: BorderSide.none,
                                            ),

                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 0,
                                                ),
                                          ),
                                          controller: caloriesController,
                                          onChanged: (str) {
                                            handleQuantityChange(str);
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Macros
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Macro nutrients',
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          "${food.macros.calories.safe.round().toString()} Cal",
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(
                        color: CONT_BACKGROUND,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      FontAwesomeIcons.drumstickBite,
                                      color: PROTEIN_COLOR,
                                      size: 15,
                                    ),
                                    SizedBox(width: 20),
                                    Text(
                                      'Protein',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  "${food.macros.protein.safe.round().toString()} ${food.quantity.unit}",
                                  style: TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      FontAwesomeIcons.breadSlice,
                                      color: CARBS_COLOR,
                                      size: 15,
                                    ),
                                    SizedBox(width: 20),
                                    Text(
                                      'Carbohydrate',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  "${food.macros.carbohydrate.safe.round().toString()} ${food.quantity.unit}",
                                  style: TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      FontAwesomeIcons.cheese,
                                      color: FAT_COLOR,
                                      size: 15,
                                    ),
                                    SizedBox(width: 20),
                                    Text(
                                      'Fat',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  "${food.macros.fat.safe.round().toString()} ${food.quantity.unit}",
                                  style: TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      FontAwesomeIcons.wheatAwn,
                                      color: FIBER_COLOR,
                                      size: 15,
                                    ),
                                    SizedBox(width: 20),
                                    Text(
                                      'Fiber',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  "${food.macros.fiber.safe.round().toString()} ${food.quantity.unit}",
                                  style: TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20),
                // Micro
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Micro nutrients',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                SizedBox(height: 20),
                Container(
                  decoration: BoxDecoration(
                    color: CONT_BACKGROUND,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  width: double.infinity,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 300,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            top: 20,
                            bottom: 0,
                            left: 12,
                            right: 12,
                          ),
                          child: microNutrientList(
                            totalConsumed: food.micros.microMap,
                            allowScroll: allowMicroScroll,
                          ),
                        ),
                      ),
                      if (!allowMicroScroll)
                        TextButton(
                          onPressed: () {
                            handleMicroScrollEnable();
                          },
                          child: Text(
                            'Show More',
                            style: TextStyle(
                              color: const Color.fromARGB(255, 104, 104, 104),
                            ),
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
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  addFood();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: PRIMARY,
                  minimumSize: Size(double.infinity, 50),
                  foregroundColor: CONT_BACKGROUND,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadiusGeometry.circular(5),
                  ),
                ),
                child: Text(
                  widget.isCreateMode ? "Add To Meal" : "Update Food",
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  handleQuantityChange(String str) {
    setState(() {
      double newQuant = double.parse(str.isEmpty ? '0' : str);
      if (newQuant < 0) {
        caloriesController.text = '0';
        newQuant = 0;
      }
      if (MAX_FOOD_QUANTITY_LIMIT < newQuant) {
        caloriesController.text = MAX_FOOD_QUANTITY_LIMIT.toString();
        newQuant = MAX_FOOD_QUANTITY_LIMIT;
      }
      updateFood(newQuant);
    });
  }

  /// Saves and closes. Create mode logs [food] in the meal; update mode
  /// saves the logged food's new quantity. Without a meal (older callers)
  /// the food is returned to the caller instead.
  Future<void> addFood() async {
    if (food.quantity.value <= 0) {
      showErrorToast(
        ApiException(code: 'LOCAL', message: 'Enter a quantity above 0'),
      );
      return;
    }
    final meal = widget.meal;
    final day = widget.day;
    if (meal == null || day == null) {
      Navigator.pop(context, food);
      return;
    }
    if (widget.isCreateMode) {
      final logged = await runWithLoader(
        context,
        () => dayService.logFood(day, meal, food),
      );
      if (logged != null && mounted) Navigator.pop(context, logged);
      return;
    }
    // Update mode edits a copy; the meal's entry changes only once saved.
    final original = widget.food;
    final previousQuantity = original.quantity.value;
    original.quantity.value = food.quantity.value;
    final saved = await runWithLoader(
      context,
      () => dayService.updateLoggedFood(meal, original).then((_) => true),
    );
    if (saved == true) {
      if (mounted) Navigator.pop(context, true);
    } else {
      original.quantity.value = previousQuantity;
    }
  }

  /// Removes this logged food from its meal (the catalog food stays).
  Future<void> removeFood() async {
    final meal = widget.meal;
    if (meal == null) return;
    final removed = await runWithLoader(
      context,
      () => dayService.removeLoggedFood(meal, widget.food).then((_) => true),
    );
    if (removed == true && mounted) Navigator.pop(context, true);
  }

  /// [food] scaled to 1 g.
  Food getStandardFood(Food food) {
    final baseQuant = food.quantity.value;
    return Food(
      id: food.id,
      userId: food.userId,
      name: food.name,
      macros: MacroNutrients(
        (food.macros.protein / baseQuant),
        (food.macros.carbohydrate / baseQuant),
        (food.macros.fat / baseQuant),
        (food.macros.fiber / baseQuant),
        (food.macros.calories / baseQuant),
      ),
      micros: MicroNutrients.fromCodes(
        food.micros.byCode.map(
          (code, m) => MapEntry(
            code,
            m == null ? null : MeasuredUnit(value: m.value / baseQuant, unit: m.unit),
          ),
        ),
      ),
      quantity: MeasuredUnit(
        value: (food.quantity.value / baseQuant),
        unit: food.quantity.unit,
      ),
      servings: food.servings,
    );
  }

  /// Scales [food]'s macros and micros to [newQuant] grams.
  void updateFood(double newQuant) {
    newQuant = newQuant.safe;
    food.macros.protein = (standard!.macros.protein * newQuant);
    food.macros.carbohydrate = (standard!.macros.carbohydrate * newQuant);
    food.macros.fat = (standard!.macros.fat * newQuant);
    food.macros.fiber = (standard!.macros.fiber * newQuant);
    food.macros.calories = (standard!.macros.calories * newQuant);

    // Every micro, in place so the micro list (built on these objects) updates.
    final standardMicros = standard!.micros.byCode;
    food.micros.byCode.forEach((code, target) {
      final std = standardMicros[code];
      if (target != null && std != null) {
        target.value = double.parse((std.value * newQuant).toStringAsFixed(2));
      }
    });

    food.quantity.value = newQuant;
  }

  @override
  void dispose() {
    super.dispose();
    caloriesController.dispose();
  }

  handleMicroScrollEnable() {
    this.allowMicroScroll = true;
    setState(() {});
  }
}
