import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Nutrition/widgets/foodAvatar.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';

/// [micros] with every value multiplied by [factor], as new [MeasuredUnit]s
/// (MicroNutrients.clone shares them, so editing a clone would edit the
/// original too).
MicroNutrients scaledMicros(MicroNutrients micros, double factor) {
  MeasuredUnit? s(MeasuredUnit? m) =>
      m == null ? null : MeasuredUnit(value: m.value * factor, unit: m.unit);
  return MicroNutrients(
    vitaminA: s(micros.vitaminA),
    vitaminC: s(micros.vitaminC),
    vitaminD: s(micros.vitaminD),
    vitaminE: s(micros.vitaminE),
    vitaminK: s(micros.vitaminK),
    thiamin: s(micros.thiamin),
    riboflavin: s(micros.riboflavin),
    niacin: s(micros.niacin),
    vitaminB6: s(micros.vitaminB6),
    folate: s(micros.folate),
    vitaminB12: s(micros.vitaminB12),
    pantothenicAcid: s(micros.pantothenicAcid),
    biotin: s(micros.biotin),
    calcium: s(micros.calcium),
    iron: s(micros.iron),
    magnesium: s(micros.magnesium),
    phosphorus: s(micros.phosphorus),
    potassium: s(micros.potassium),
    sodium: s(micros.sodium),
    zinc: s(micros.zinc),
    copper: s(micros.copper),
    manganese: s(micros.manganese),
    selenium: s(micros.selenium),
    iodine: s(micros.iodine),
    chromium: s(micros.chromium),
    molybdenum: s(micros.molybdenum),
    fluoride: s(micros.fluoride),
    chloride: s(micros.chloride),
  );
}

/// A copy of [food] that shares no mutable nutrient objects with it, so it
/// can be scaled or logged without touching the catalog food or another
/// day's entry.
Food copyFood(Food food) => food.clone(micros: scaledMicros(food.micros, 1));

/// [m]'s value in [targetUnit] (g, mg or mcg), or null if it can't be
/// converted.
double? _convertUnit(MeasuredUnit m, String targetUnit) {
  const toMcg = {'g': 1000000.0, 'mg': 1000.0, 'mcg': 1.0};
  var unit = m.unit.trim().toLowerCase();
  if (unit == 'µg' || unit == 'ug' || unit == 'μg') unit = 'mcg';
  final from = toMcg[unit];
  final to = toMcg[targetUnit];
  if (from == null || to == null) return null;
  return m.value * from / to;
}

/// Pick how much of a food was eaten. In create mode "Add to [meal]" adds it
/// to [meal] of [day] and saves the day; in update mode (a food in a meal)
/// "Save changes" saves the new quantity and the delete action removes it
/// from the meal. Without a meal and day the food is returned to the caller.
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
  final quantityController = TextEditingController();
  Food? standard;
  var dayService = locator<DayService>();

  /// Micros shown before "Show all".
  static const _microPreviewCount = 5;
  bool showAllMicros = false;

  /// Grams added or taken by the − / + buttons.
  static const _step = 10.0;

  /// The food being edited: always a copy, so leaving without saving
  /// changes nothing (and the catalog food is never scaled in place).
  late final Food food = copyFood(widget.food);

  @override
  void initState() {
    super.initState();
    quantityController.text = food.quantity.value.round().toString();
    standard = getStandardFood(food);
  }

  bool get _inGrams => food.quantity.unit.trim().toLowerCase() == 'g';

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: BACKGROUND,
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          title: Text(
            widget.isCreateMode ? 'Add food' : 'Edit food',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
              color: TEXT_PRIMARY,
            ),
          ),
          backgroundColor: BACKGROUND,
          scrolledUnderElevation: 0,
          foregroundColor: TEXT_PRIMARY,
          actions: [
            if (!widget.isCreateMode && widget.meal != null)
              Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: IconButton(
                  tooltip: 'Remove from meal',
                  onPressed: removeFood,
                  style: IconButton.styleFrom(
                    backgroundColor: ACCENT.withValues(alpha: 0.10),
                  ),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: ACCENT,
                    size: 20.sp,
                  ),
                ),
              ),
          ],
        ),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(18.w, 4.h, 18.w, 28.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _overviewCard(),
              _SectionLabel(title: 'Amount'),
              _amountCard(),
              ..._microSection(),
            ],
          ),
        ),
        bottomNavigationBar: _saveBar(),
      ),
    );
  }

  // ---------------------------------------------------------------- overview

  Widget _overviewCard() {
    final m = food.macros;
    final mealName = widget.meal?.mealName;
    final String? subtitle = mealName == null
        ? null
        : widget.isCreateMode
        ? 'Adding to $mealName'
        : 'Logged in $mealName';

    // Calories each macro gives, for the ring and the % column.
    final pKcal = m.protein.safe * 4;
    final cKcal = m.carbohydrate.safe * 4;
    final fKcal = m.fat.safe * 9;
    final macroKcal = pKcal + cKcal + fKcal;
    String share(double kcal) =>
        macroKcal <= 0 ? '–' : '${(kcal / macroKcal * 100).round()}%';

    return Container(
      decoration: _cardDecoration(),
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FoodAvatar(name: food.name, size: 52),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w700,
                        color: TEXT_PRIMARY,
                        height: 1.2,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: TEXT_SECONDARY,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 16.h),
            child: Divider(height: 1, thickness: 1, color: BORDER_SECONDARY),
          ),
          Row(
            children: [
              SizedBox(
                width: 108.w,
                height: 108.w,
                child: CustomPaint(
                  painter: _MacroRingPainter(
                    parts: [
                      (pKcal, PROTEIN_COLOR),
                      (cKcal, CARBS_COLOR),
                      (fKcal, FAT_COLOR),
                    ],
                    track: BORDER_PRIMARY.withValues(alpha: 0.5),
                    stroke: 10.w,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          m.calories.safe.round().toString(),
                          style: TextStyle(
                            fontSize: 24.sp,
                            fontWeight: FontWeight.w800,
                            color: TEXT_PRIMARY,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          'kcal',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: TEXT_SECONDARY,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: 20.w),
              Expanded(
                child: Column(
                  children: [
                    _MacroLegendRow(
                      icon: FontAwesomeIcons.drumstickBite,
                      color: PROTEIN_COLOR,
                      label: 'Protein',
                      grams: m.protein,
                      share: share(pKcal),
                    ),
                    _MacroLegendRow(
                      icon: FontAwesomeIcons.breadSlice,
                      color: CARBS_COLOR,
                      label: 'Carbs',
                      grams: m.carbohydrate,
                      share: share(cKcal),
                    ),
                    _MacroLegendRow(
                      icon: FontAwesomeIcons.cheese,
                      color: FAT_COLOR,
                      label: 'Fat',
                      grams: m.fat,
                      share: share(fKcal),
                    ),
                    _MacroLegendRow(
                      icon: FontAwesomeIcons.wheatAwn,
                      color: FIBER_COLOR,
                      label: 'Fiber',
                      grams: m.fiber,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ amount

  /// Quick amounts: the food's named servings, then a few round gram
  /// amounts it doesn't already have.
  List<(String, double)> get _presets {
    if (!_inGrams) return const [];
    final presets = <(String, double)>[];
    // A serving's unit is its name ("cup") and its value its weight in g.
    for (final s in food.servings) {
      final name = s.unit.trim();
      final lower = name.toLowerCase();
      if (name.isEmpty || lower == 'g' || lower == 'grams' || s.value <= 0) {
        continue;
      }
      final grams = s.value.roundToDouble();
      if (grams <= 0) continue;
      presets.add(('$name · ${_fmt(grams)} g', grams));
    }
    for (final g in const [50.0, 100.0, 200.0]) {
      if (!presets.any((p) => p.$2 == g)) presets.add(('${_fmt(g)} g', g));
    }
    return presets;
  }

  Widget _amountCard() {
    final q = food.quantity.value;
    final presets = _presets;
    return Container(
      decoration: _cardDecoration(),
      padding: EdgeInsets.all(14.w),
      child: Column(
        children: [
          Row(
            children: [
              _StepButton(
                icon: Icons.remove_rounded,
                tooltip: 'Less',
                onTap: q > 0
                    ? () => setQuantity(((q / _step).ceil() - 1) * _step)
                    : null,
              ),
              Expanded(
                child: Column(
                  children: [
                    TextField(
                      controller: quantityController,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      cursorColor: PRIMARY,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      style: TextStyle(
                        fontSize: 30.sp,
                        fontWeight: FontWeight.w800,
                        color: TEXT_PRIMARY,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onChanged: handleQuantityChange,
                    ),
                    Text(
                      _inGrams ? 'grams' : food.quantity.unit,
                      style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
                    ),
                  ],
                ),
              ),
              _StepButton(
                icon: Icons.add_rounded,
                tooltip: 'More',
                onTap: q < MAX_FOOD_QUANTITY_LIMIT
                    ? () => setQuantity(((q / _step).floor() + 1) * _step)
                    : null,
              ),
            ],
          ),
          if (presets.isNotEmpty) ...[
            SizedBox(height: 14.h),
            SizedBox(
              height: 34.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: presets.length,
                separatorBuilder: (_, _) => SizedBox(width: 8.w),
                itemBuilder: (context, i) {
                  final (label, grams) = presets[i];
                  return _PresetChip(
                    label: label,
                    selected: q == grams,
                    onTap: () => setQuantity(grams),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ micros

  List<Widget> _microSection() {
    // Which micros the food has data for, judged per gram so they don't
    // vanish while the amount is 0.
    final perGram = standard!.micros.microMap;
    final rows = <_MicroRowData>[];
    food.micros.microMap.forEach((name, value) {
      final base = perGram[name];
      if (value == null || base == null || base.value.safe <= 0) return;
      final rda = MicroNutrients.microRDA[name];
      double? pct;
      if (rda != null && rda.value > 0) {
        final inRdaUnit = _convertUnit(value, rda.unit) ?? value.value;
        pct = inRdaUnit / rda.value * 100;
      }
      rows.add(_MicroRowData(name, value, pct));
    });
    // Scaling is linear, so this order holds whatever the amount.
    rows.sort((a, b) => (b.pct ?? -1).compareTo(a.pct ?? -1));

    final canCollapse = rows.length > _microPreviewCount;
    final visible = showAllMicros || !canCollapse
        ? rows
        : rows.take(_microPreviewCount).toList();

    return [
      _SectionLabel(
        title: 'Micronutrients',
        meta: rows.isEmpty ? null : '% daily value',
      ),
      Container(
        decoration: _cardDecoration(),
        clipBehavior: Clip.antiAlias,
        child: rows.isEmpty
            ? Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
                child: Text(
                  'No micronutrient data for this food.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.sp, color: TEXT_SECONDARY),
                ),
              )
            : AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    for (var i = 0; i < visible.length; i++) ...[
                      _MicroRow(data: visible[i]),
                      if (i < visible.length - 1)
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 16.w,
                          endIndent: 16.w,
                          color: BORDER_SECONDARY,
                        ),
                    ],
                    if (canCollapse)
                      InkWell(
                        onTap: () =>
                            setState(() => showAllMicros = !showAllMicros),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: BORDER_SECONDARY),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                showAllMicros
                                    ? 'Show less'
                                    : 'Show all ${rows.length}',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w600,
                                  color: PRIMARY,
                                ),
                              ),
                              Icon(
                                showAllMicros
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 20.sp,
                                color: PRIMARY,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    ];
  }

  // -------------------------------------------------------------- save bar

  Widget _saveBar() {
    final mealName = widget.meal?.mealName;
    final label = widget.isCreateMode
        ? (mealName == null ? 'Add to meal' : 'Add to $mealName')
        : 'Save changes';
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 12.h),
        decoration: BoxDecoration(
          color: BACKGROUND,
          border: Border(top: BorderSide(color: BORDER_SECONDARY)),
        ),
        child: SizedBox(
          height: 52.h,
          child: ElevatedButton(
            onPressed: addFood,
            style: ElevatedButton.styleFrom(
              backgroundColor: PRIMARY,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 18.w),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    '${food.macros.calories.safe.round()} kcal',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- logic

  void handleQuantityChange(String str) {
    setState(() {
      double newQuant = double.tryParse(str) ?? 0;
      if (newQuant < 0) {
        _setFieldText('0');
        newQuant = 0;
      }
      if (MAX_FOOD_QUANTITY_LIMIT < newQuant) {
        _setFieldText(MAX_FOOD_QUANTITY_LIMIT.round().toString());
        newQuant = MAX_FOOD_QUANTITY_LIMIT;
      }
      updateFood(newQuant);
    });
  }

  /// Sets the amount from a button or preset, updating the field to match.
  void setQuantity(double grams) {
    final q = grams.clamp(0.0, MAX_FOOD_QUANTITY_LIMIT).toDouble();
    HapticFeedback.selectionClick();
    setState(() {
      _setFieldText(q.round().toString());
      updateFood(q);
    });
  }

  void _setFieldText(String text) {
    quantityController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// True while saving, so a double tap can't add the food twice.
  bool _saving = false;

  /// Saves and closes. Create mode adds [food] to the meal; update mode
  /// replaces the meal's entry with the edited copy. Either way the day is
  /// saved on the device. Without a meal and day the food is returned to the
  /// caller instead.
  Future<void> addFood() async {
    FocusScope.of(context).unfocus();
    if (_saving) return;
    if (food.quantity.value <= 0) {
      showErrorToast('Enter a quantity above 0');
      return;
    }
    final meal = widget.meal;
    final day = widget.day;
    if (meal == null || day == null) {
      Navigator.pop(context, food);
      return;
    }
    _saving = true;
    final List<Food> previousFoods = meal.foods;
    try {
      if (widget.isCreateMode) {
        meal.foods = [...meal.foods, food];
      } else {
        // Update mode edits a copy; the meal's entry changes only once saved.
        meal.foods = [
          for (final f in meal.foods) identical(f, widget.food) ? food : f,
        ];
      }
      await dayService.updateDayData(day);
    } catch (e) {
      meal.foods = previousFoods;
      _saving = false;
      showErrorToast(e);
      return;
    }
    if (mounted) Navigator.pop(context, food);
  }

  /// Removes this food from its meal (the catalog food stays).
  Future<void> removeFood() async {
    final meal = widget.meal;
    final day = widget.day;
    if (meal == null || day == null || _saving) return;
    _saving = true;
    final List<Food> previousFoods = meal.foods;
    try {
      meal.foods = meal.foods.where((f) => !identical(f, widget.food)).toList();
      await dayService.updateDayData(day);
    } catch (e) {
      meal.foods = previousFoods;
      _saving = false;
      showErrorToast(e);
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  /// [food] scaled to 1 g.
  Food getStandardFood(Food food) {
    final baseQuant = food.quantity.value;
    return Food(
      name: food.name,
      macros: MacroNutrients(
        (food.macros.protein / baseQuant),
        (food.macros.carbohydrate / baseQuant),
        (food.macros.fat / baseQuant),
        (food.macros.fiber / baseQuant),
        (food.macros.calories / baseQuant),
      ),
      micros: scaledMicros(food.micros, 1 / baseQuant),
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

    // Every micro, in place so the micro rows (built on these objects) update.
    final standardMicros = standard!.micros.microMap;
    food.micros.microMap.forEach((name, target) {
      final std = standardMicros[name];
      if (target != null && std != null) {
        target.value = double.parse((std.value * newQuant).toStringAsFixed(2));
      }
    });

    food.quantity.value = newQuant;
  }

  @override
  void dispose() {
    quantityController.dispose();
    super.dispose();
  }
}

// ------------------------------------------------------------------ helpers

/// Whole numbers from 10 up, one decimal below (trailing ".0" dropped).
String _fmt(double value) {
  final v = value.safe;
  if (v >= 10) return v.round().toString();
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

BoxDecoration _cardDecoration() => BoxDecoration(
  color: CONT_BACKGROUND,
  borderRadius: BorderRadius.circular(14.r),
  border: Border.all(color: BORDER_SECONDARY),
);

/// Small caps label above a card, with an optional meta text.
class _SectionLabel extends StatelessWidget {
  final String title;
  final String? meta;
  const _SectionLabel({required this.title, this.meta});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 12.sp,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
      color: TEXT_SECONDARY,
    );
    return Padding(
      padding: EdgeInsets.only(top: 22.h, bottom: 8.h, left: 4.w),
      child: Row(
        children: [
          Text(title.toUpperCase(), style: style),
          if (meta != null)
            Text(
              '  ·  $meta',
              style: style.copyWith(
                fontWeight: FontWeight.w500,
                letterSpacing: 0,
              ),
            ),
        ],
      ),
    );
  }
}

/// One macro beside the ring: icon, name, grams and its share of calories.
class _MacroLegendRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final double grams;

  /// Share of the food's calories; null for fiber, which adds none here.
  final String? share;

  const _MacroLegendRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.grams,
    this.share,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5.h),
      child: Row(
        children: [
          Container(
            width: 24.w,
            height: 24.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(7.r),
            ),
            child: Icon(icon, size: 11.sp, color: color),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
                color: TEXT_PRIMARY,
              ),
            ),
          ),
          Text(
            '${_fmt(grams)} g',
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
              color: TEXT_PRIMARY,
            ),
          ),
          SizedBox(
            width: 40.w,
            child: Text(
              share ?? '',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
            ),
          ),
        ],
      ),
    );
  }
}

/// A ring split by each macro's share of calories.
class _MacroRingPainter extends CustomPainter {
  final List<(double, Color)> parts;
  final Color track;
  final double stroke;
  _MacroRingPainter({
    required this.parts,
    required this.track,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);

    final total = parts.fold<double>(0, (s, p) => s + p.$1.safe);
    if (total <= 0) return;
    final shown = parts.where((p) => p.$1.safe > 0).length;
    final gap = shown > 1 ? 0.05 : 0.0;
    var start = -math.pi / 2;
    for (final (value, color) in parts) {
      final sweep = value.safe / total * 2 * math.pi;
      if (sweep <= 0) continue;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.001),
        false,
        paint..color = color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_MacroRingPainter old) =>
      old.stroke != stroke ||
      old.track != track ||
      !listEquals(old.parts, parts);
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? PRIMARY.withValues(alpha: 0.10) : BORDER_SECONDARY,
        borderRadius: BorderRadius.circular(12.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(12.r),
          onTap: onTap,
          child: SizedBox(
            width: 48.w,
            height: 48.w,
            child: Icon(
              icon,
              size: 24.sp,
              color: enabled ? PRIMARY : TEXT_SECONDARY.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? PRIMARY.withValues(alpha: 0.14) : CONT_BACKGROUND,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: selected ? PRIMARY : BORDER_PRIMARY),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
              color: selected ? PRIMARY : TEXT_SECONDARY,
            ),
          ),
        ),
      ),
    );
  }
}

class _MicroRowData {
  final String name;
  final MeasuredUnit value;

  /// % of the daily value; null when there's no reference for it.
  final double? pct;
  const _MicroRowData(this.name, this.value, this.pct);
}

/// A micronutrient: name, amount, % daily value and a bar for it.
class _MicroRow extends StatelessWidget {
  final _MicroRowData data;
  const _MicroRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final pct = data.pct?.safe;
    final full = pct != null && pct >= 100;
    final barColor = full ? CARBS_COLOR : PRIMARY;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data.name,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: TEXT_PRIMARY,
                  ),
                ),
              ),
              Text(
                '${_fmt(data.value.value)} ${data.value.unit}',
                style: TextStyle(fontSize: 13.sp, color: TEXT_SECONDARY),
              ),
              SizedBox(
                width: 52.w,
                child: Text(
                  pct == null ? '–' : '${pct.round()}%',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                    color: full ? CARBS_COLOR : TEXT_PRIMARY,
                  ),
                ),
              ),
            ],
          ),
          if (pct != null) ...[
            SizedBox(height: 8.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(4.r),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0.0, 1.0),
                minHeight: 5.h,
                color: barColor,
                backgroundColor: barColor.withValues(alpha: 0.12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
