import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/src/features/Nutrition/services/foods.service.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';

/// The food library as a page of its own.
class FoodManagementPage extends StatelessWidget {
  const FoodManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BACKGROUND,
      appBar: AppBar(
        foregroundColor: TEXT_PRIMARY,
        title: const Text('Food Management'),
        backgroundColor: BACKGROUND,
        scrolledUnderElevation: 0,
      ),
      body: const FoodManagementView(),
    );
  }
}

/// The user's food library: search and delete foods. Shown as the Food tab
/// of the data management page (and inside [FoodManagementPage]).
class FoodManagementView extends StatefulWidget {
  const FoodManagementView({super.key});

  @override
  State<FoodManagementView> createState() => _FoodManagementViewState();
}

class _FoodManagementViewState extends State<FoodManagementView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final foodService = locator<FoodService>();
  final searchController = TextEditingController();

  /// Every saved food (stored on the device).
  List<Food> _allFoods = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadFoods();
  }

  void _loadFoods() {
    _allFoods = foodService.getAllFoods();
    if (mounted) setState(() {});
  }

  /// The foods matching [_query], filtered in memory.
  List<Food> get _visibleFoods {
    if (_query.isEmpty) return _allFoods;
    final q = _query.toLowerCase();
    return _allFoods
        .where((food) => food.name.toLowerCase().contains(q))
        .toList();
  }

  void _onSearchChanged(String value) {
    setState(() => _query = value.trim());
  }

  void _clearSearch() {
    searchController.clear();
    _onSearchChanged('');
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(Food food) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CONT_BACKGROUND,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('Delete food?', style: TextStyle(color: TEXT_PRIMARY)),
        content: Text(
          'Remove "${food.name}" from your food library. '
          'Days where you already tracked it stay unchanged.',
          style: TextStyle(color: TEXT_SECONDARY, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: ACCENT,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await foodService.removeFood(food);
    } catch (e) {
      showErrorToast(e);
      return;
    }
    Fluttertoast.showToast(msg: '"${food.name}" removed');
    _loadFoods();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final foods = _visibleFoods;
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
      child: Column(
        children: [
          _searchField(),
          SizedBox(height: 12.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${foods.length} ${foods.length == 1 ? 'food' : 'foods'}',
              style: TextStyle(
                color: TEXT_SECONDARY,
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          SizedBox(height: 8.h),
          Expanded(
            child: RefreshIndicator(
              color: PRIMARY,
              onRefresh: () async => _loadFoods(),
              child: foods.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [SizedBox(height: 100.h), _emptyState()],
                    )
                  // Built lazily, so a long library stays cheap to scroll.
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(bottom: 16.h),
                      itemCount: foods.length,
                      separatorBuilder: (_, _) => SizedBox(height: 8.h),
                      itemBuilder: (context, i) => _foodTile(foods[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12.r),
      borderSide: BorderSide(color: BORDER_PRIMARY),
    );
    return TextField(
      controller: searchController,
      onChanged: _onSearchChanged,
      style: TextStyle(color: TEXT_PRIMARY, fontSize: 14.sp),
      decoration: InputDecoration(
        hintText: 'Search your foods',
        hintStyle: TextStyle(color: TEXT_TERTIARY, fontSize: 14.sp),
        prefixIcon: Icon(Icons.search_rounded, color: TEXT_SECONDARY),
        suffixIcon: searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: _clearSearch,
                tooltip: 'Clear',
                icon: Icon(
                  Icons.close_rounded,
                  color: TEXT_SECONDARY,
                  size: 20.sp,
                ),
              ),
        filled: true,
        fillColor: CONT_BACKGROUND,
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

  Widget _foodTile(Food food) {
    final macros = food.macros;
    final quantity = food.quantity;
    return Container(
      decoration: BoxDecoration(
        color: CONT_BACKGROUND,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12.w, 12.h, 4.w, 12.h),
        child: Row(
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PRIMARY.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Text(
                food.name.trim().isEmpty
                    ? '?'
                    : food.name.trim()[0].toUpperCase(),
                style: TextStyle(
                  color: PRIMARY,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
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
                            color: TEXT_PRIMARY,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        '${macros.calories.round()} kcal',
                        style: TextStyle(
                          color: TEXT_SECONDARY,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 4.h,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _macroPill('P', macros.protein, PROTEIN_COLOR),
                      _macroPill('C', macros.carbohydrate, CARBS_COLOR),
                      _macroPill('F', macros.fat, FAT_COLOR),
                      Text(
                        'per ${quantity.value.round()}${quantity.unit}',
                        style: TextStyle(color: TEXT_TERTIARY, fontSize: 10.sp),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _confirmDelete(food),
              icon: Icon(
                Icons.delete_outline_rounded,
                color: ACCENT,
                size: 20.sp,
              ),
              tooltip: 'Delete',
            ),
          ],
        ),
      ),
    );
  }

  Widget _macroPill(String letter, double grams, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        '$letter ${grams.round()}g',
        style: TextStyle(
          color: color,
          fontSize: 10.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _emptyState() {
    final String message = _query.isNotEmpty
        ? 'No foods match "$_query".'
        : "You haven't added any foods yet.\n"
              'Foods you create with AI show up here.';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.no_meals_rounded, color: TEXT_TERTIARY, size: 48.sp),
          SizedBox(height: 12.h),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: TEXT_SECONDARY,
              fontSize: 13.sp,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
