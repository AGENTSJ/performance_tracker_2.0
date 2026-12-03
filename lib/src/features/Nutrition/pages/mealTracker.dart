import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';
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
      final suggestions = await foodService.suggestFoods(
        widget.meal,
        widget.day,
      );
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
      if (food.id != null
          ? selectedFood.id == food.id
          : selectedFood.name == food.name) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BACKGROUND,
      appBar: AppBar(
        title: Text(
          widget.meal.mealName,
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w700,
            color: TEXT_PRIMARY,
          ),
        ),
        backgroundColor: BACKGROUND,
        foregroundColor: TEXT_PRIMARY,
        scrolledUnderElevation: 0,
      ),
      body: Column(
        children: [
          // Search and actions stay pinned; only the lists below scroll.
          Padding(
            padding: EdgeInsets.fromLTRB(18.w, 4.h, 18.w, 0),
            child: Column(
              children: [
                _searchField(),
                SizedBox(height: 12.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [_personalFoodsChip(), _createWithAiButton()],
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 28.h),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, if (current != null) current],
                ),
                child: showSearchRes ? _searchResults() : _mealOverview(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      controller: foodNameControl,
      textInputAction: TextInputAction.search,
      textCapitalization: TextCapitalization.sentences,
      style: TextStyle(fontSize: 15.sp, color: TEXT_PRIMARY),
      cursorColor: PRIMARY,
      decoration: InputDecoration(
        hintText: 'Search foods',
        hintStyle: TextStyle(fontSize: 15.sp, color: TEXT_SECONDARY),
        filled: true,
        fillColor: CONT_BACKGROUND,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 14.h),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: TEXT_SECONDARY,
          size: 22.sp,
        ),
        suffixIcon: foodNameControl.text.isEmpty
            ? null
            : IconButton(
                onPressed: _clearQuery,
                tooltip: 'Clear',
                icon: Icon(
                  Icons.cancel_rounded,
                  color: TEXT_SECONDARY.withValues(alpha: 0.7),
                  size: 20.sp,
                ),
              ),
        border: border(BORDER_SECONDARY),
        enabledBorder: border(BORDER_SECONDARY),
        focusedBorder: border(PRIMARY, 1.4),
      ),
      onChanged: (str) {
        handleSearchChange(str);
      },
    );
  }

  void _clearQuery() {
    foodNameControl.clear();
    handleSearchChange('');
  }

  Widget _createWithAiButton() {
    return Material(
      color: PRIMARY,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: handleAICustomFood,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
          child: ValueListenableBuilder(
            valueListenable: foodService.aiFoodGenNotifier,
            builder: (context, state, child) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  state.status == AiFoodGenStatus.generating
                      ? SpinKitThreeBounce(color: Colors.white, size: 14.sp)
                      : Icon(
                          FontAwesomeIcons.wandSparkles,
                          color: Colors.white,
                          size: 13.w,
                        ),
                  SizedBox(width: 8.w),
                  Text(
                    'Create with AI',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.sp,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _searchResults() {
    final query = foodNameControl.text.trim();
    final Widget content;
    if (fetching) {
      content = const _SkeletonList();
    } else if (searchfoods.isEmpty) {
      final noPersonalFoods = personalOnly && query.isEmpty;
      content = _EmptyState(
        icon: noPersonalFoods
            ? Icons.person_outline_rounded
            : Icons.search_off_rounded,
        title: noPersonalFoods
            ? "You haven't created any foods yet"
            : 'No matches for "$query"',
        message: noPersonalFoods
            ? 'Foods you create will show up here.'
            : 'Describe it and AI will work out the nutrition for you.',
        actionLabel: 'Create with AI',
        onAction: handleAICustomFood,
      );
    } else {
      content = _FoodCard(
        children: [
          for (final food in searchfoods)
            _FoodTile(
              food: food,
              amountLabel: 'per ${_amount(food)}',
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: TEXT_SECONDARY,
                size: 22.sp,
              ),
              onTap: () => showAddFoodModal(food),
            ),
        ],
      );
    }

    return Column(
      key: const ValueKey('search'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: personalOnly ? 'Personal foods' : 'Results',
          meta: fetching || searchfoods.isEmpty
              ? null
              : '${searchfoods.length}',
          action: _HeaderAction(label: 'Close', onTap: handleSearchClose),
        ),
        content,
      ],
    );
  }

  Widget _mealOverview() {
    final foods = widget.meal.foods;
    final totalKcal = foods.fold<double>(
      0,
      (sum, f) => sum + f.macros.calories.safe,
    );
    return Column(
      key: const ValueKey('overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loadingSuggestions) ...[
          const _SectionHeader(title: 'Suggested'),
          const _SkeletonList(count: 2),
        ] else if (suggestedFoods.isNotEmpty) ...[
          _SectionHeader(
            title: 'Suggested',
            meta: '${suggestedFoods.length}',
            expanded: showSuggested,
            onToggle: () => setState(() => showSuggested = !showSuggested),
          ),
          _Collapsible(
            expanded: showSuggested,
            child: _FoodCard(
              children: [
                for (final food in suggestedFoods)
                  _FoodTile(
                    food: food,
                    amountLabel: _amount(food),
                    trailing: _AddBadge(
                      busy: loggingSuggestions.contains(food),
                    ),
                    onTap: () => handleSelectSuggestedFood(food),
                  ),
              ],
            ),
          ),
        ],
        _SectionHeader(
          title: 'In this meal',
          meta: foods.isEmpty ? null : '${_fmt(totalKcal)} kcal',
        ),
        if (foods.isEmpty)
          _EmptyState(
            icon: FontAwesomeIcons.bowlRice,
            title: 'Nothing logged yet',
            message: 'Search above or tap a suggestion to add food.',
          )
        else
          _FoodCard(
            children: [
              for (final food in foods)
                _FoodTile(
                  food: food,
                  amountLabel: _amount(food),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: TEXT_SECONDARY,
                    size: 22.sp,
                  ),
                  onTap: () => showAddFoodModalUpdateMode(food),
                ),
            ],
          ),
      ],
    );
  }

  static String _amount(Food food) =>
      '${_fmt(food.quantity.value)} ${food.quantity.unit}';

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
      color: on ? PRIMARY.withValues(alpha: 0.14) : CONT_BACKGROUND,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: togglePersonalOnly,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          // 1px border + 7px padding lines up with the AI button's 8px.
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

/// Small caps label above a list, with an optional meta text and action.
/// Given [onToggle], the whole header toggles the section and shows a
/// chevron that turns with [expanded].
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? meta;
  final Widget? action;
  final bool expanded;
  final VoidCallback? onToggle;
  const _SectionHeader({
    required this.title,
    this.meta,
    this.action,
    this.expanded = true,
    this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 12.sp,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
      color: TEXT_SECONDARY,
    );
    final row = SizedBox(
      height: 26.h,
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
          const Spacer(),
          ?action,
          if (onToggle != null)
            AnimatedRotation(
              turns: expanded ? 0 : -0.25,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: TEXT_SECONDARY,
                size: 22.sp,
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: 22.h, bottom: 8.h),
      child: onToggle == null
          ? Padding(
              padding: EdgeInsets.only(left: 4.w),
              child: row,
            )
          : InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(8.r),
              child: Padding(
                padding: EdgeInsets.only(left: 4.w, right: 4.w),
                child: row,
              ),
            ),
    );
  }
}

/// Slides [child] open and shut (with a fade) as [expanded] changes. The
/// child stays visible while it folds, the way ExpansionTile does it.
class _Collapsible extends StatefulWidget {
  final bool expanded;
  final Widget child;
  const _Collapsible({required this.expanded, required this.child});

  @override
  State<_Collapsible> createState() => _CollapsibleState();
}

class _CollapsibleState extends State<_Collapsible>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: widget.expanded ? 1 : 0,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOut,
  );

  @override
  void didUpdateWidget(_Collapsible oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded != oldWidget.expanded) {
      widget.expanded ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        // Fully shut: drop the child so its rows can't be focused or tapped.
        if (_controller.isDismissed) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: _curve.value,
            child: Opacity(opacity: _curve.value, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _HeaderAction extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _HeaderAction({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8.r),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
            color: PRIMARY,
          ),
        ),
      ),
    );
  }
}

/// A rounded card holding rows separated by inset dividers.
class _FoodCard extends StatelessWidget {
  final List<Widget> children;
  const _FoodCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.r),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 70.w,
                  color: BORDER_SECONDARY,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FoodTile extends StatelessWidget {
  final Food food;

  /// e.g. "150 g" or "per 100 g": the amount the macros shown are for.
  final String amountLabel;
  final Widget trailing;
  final VoidCallback onTap;

  const _FoodTile({
    required this.food,
    required this.amountLabel,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final m = food.macros;
    final muted = TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY);
    InlineSpan macro(String label, double value, Color color) => TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            width: 6.w,
            height: 6.w,
            margin: EdgeInsets.only(right: 4.w),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        TextSpan(text: '$label ${_fmt(value)}g   '),
      ],
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          child: Row(
            children: [
              _FoodAvatar(name: food.name),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            food.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w600,
                              color: TEXT_PRIMARY,
                            ),
                          ),
                        ),
                        if (food.userId != null) ...[
                          SizedBox(width: 5.w),
                          Icon(
                            Icons.person_rounded,
                            size: 13.sp,
                            color: PRIMARY,
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text.rich(
                      TextSpan(
                        style: muted,
                        children: [
                          TextSpan(text: '$amountLabel   '),
                          macro('P', m.protein, PROTEIN_COLOR),
                          macro('C', m.carbohydrate, CARBS_COLOR),
                          macro('F', m.fat, FAT_COLOR),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 10.w),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    m.calories.safe.round().toString(),
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                      color: TEXT_PRIMARY,
                    ),
                  ),
                  Text('kcal', style: muted.copyWith(fontSize: 11.sp)),
                ],
              ),
              SizedBox(width: 8.w),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// The food's initial on a tint picked from its name, so a list of foods
/// reads at a glance.
class _FoodAvatar extends StatelessWidget {
  final String name;
  const _FoodAvatar({required this.name});

  static const _tints = [
    PROTEIN_COLOR,
    CARBS_COLOR,
    FAT_COLOR,
    FIBER_COLOR,
    ACCENT,
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    final tint =
        _tints[trimmed.codeUnits.fold<int>(0, (a, c) => a + c) % _tints.length];
    return Container(
      width: 44.w,
      height: 44.w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 18.sp,
          fontWeight: FontWeight.w700,
          color: tint,
        ),
      ),
    );
  }
}

/// The "+" on a suggestion, or a spinner while it is being logged.
class _AddBadge extends StatelessWidget {
  final bool busy;
  const _AddBadge({required this.busy});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30.w,
      height: 30.w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: PRIMARY.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: busy
          ? SizedBox(
              width: 14.w,
              height: 14.w,
              child: CircularProgressIndicator(strokeWidth: 2, color: PRIMARY),
            )
          : Icon(Icons.add_rounded, size: 18.sp, color: PRIMARY),
    );
  }
}

/// Placeholder rows that pulse while foods load.
class _SkeletonList extends StatefulWidget {
  final int count;
  const _SkeletonList({this.count = 4});

  @override
  State<_SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<_SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height, [double radius = 6]) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: BORDER_PRIMARY.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(radius.r),
      ),
    );
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
      child: _FoodCard(
        children: [
          for (var i = 0; i < widget.count; i++)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
              child: Row(
                children: [
                  bar(44.w, 44.w, 12),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(i.isEven ? 150.w : 110.w, 13.h),
                        SizedBox(height: 8.h),
                        bar(i.isEven ? 190.w : 160.w, 10.h),
                      ],
                    ),
                  ),
                  bar(28.w, 14.h),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 28.h),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Container(
            width: 56.w,
            height: 56.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: PRIMARY.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: PRIMARY, size: 22.sp),
          ),
          SizedBox(height: 14.h),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              color: TEXT_PRIMARY,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.sp, color: TEXT_SECONDARY),
          ),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(height: 16.h),
            TextButton.icon(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: PRIMARY,
                backgroundColor: PRIMARY.withValues(alpha: 0.10),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              icon: Icon(FontAwesomeIcons.wandSparkles, size: 13.sp),
              label: Text(
                actionLabel!,
                style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
