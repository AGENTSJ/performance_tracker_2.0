import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/src/features/Nutrition/services/foods.service.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';

/// The user's food library: search, filter and delete foods. Shown as the
/// Food tab of the data management page.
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

  /// The first page of foods matching [_query]; the backend does the search.
  List<Food> _foods = [];

  /// How many foods match [_query] in all, shown when it's more than [_foods].
  int _totalFoods = 0;
  String _query = '';

  /// Only the foods the user created, leaving out the app defaults.
  bool _personalOnly = false;
  bool _loading = true;
  Object? _error;
  Timer? _searchDebounce;

  /// Bumped on every load so a slow, older response can't replace a newer one.
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _loadFoods();
  }

  Future<void> _loadFoods({bool silent = false}) async {
    final loadId = ++_loadId;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await foodService.listFoods(
        search: _query,
        personalOnly: _personalOnly,
      );
      if (loadId != _loadId) return;
      _foods = page.items;
      _totalFoods = page.totalRecords;
      _error = null;
      _addServerFoods(loadId, page.items);
    } catch (e) {
      if (loadId != _loadId) return;
      if (silent) {
        showErrorToast(e);
      } else {
        _error = e;
      }
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  /// Adds the server's matching foods that aren't on the device once (and
  /// if) the server answers.
  Future<void> _addServerFoods(int loadId, List<Food> local) async {
    final merged = await foodService.searchServerFoods(_query, local, personalOnly: _personalOnly);
    if (loadId != _loadId || !mounted || merged.length == local.length) return;
    setState(() => _foods = merged);
  }

  /// Searches once the user stops typing for a moment.
  void _onSearchChanged(String value) {
    _query = value.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => _loadFoods(silent: true),
    );
    // Shows or hides the clear button.
    setState(() {});
  }

  void _clearSearch() {
    searchController.clear();
    _onSearchChanged('');
  }

  void _setPersonalOnly(bool value) {
    if (value == _personalOnly) return;
    _searchDebounce?.cancel();
    setState(() => _personalOnly = value);
    _loadFoods();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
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
    final removed = await runWithLoader(
      context,
      () => foodService.removeFood(food).then((_) => true),
    );
    if (removed != true || !mounted) return;
    Fluttertoast.showToast(msg: '"${food.name}" removed');
    setState(() {
      if (_foods.remove(food)) _totalFoods--;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final foods = _foods;
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
      child: Column(
        children: [
          _searchField(),
          SizedBox(height: 12.h),
          _filterTabs(),
          SizedBox(height: 12.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _loading
                  ? ''
                  : _totalFoods > foods.length
                  ? 'Showing ${foods.length} of $_totalFoods foods'
                  : '${foods.length} ${foods.length == 1 ? 'food' : 'foods'}',
              style: TextStyle(
                color: TEXT_SECONDARY,
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          SizedBox(height: 8.h),
          Expanded(
            child: _loading
                ? const Center(child: LoadingPage())
                : _error != null
                ? ErrorRetryView(error: _error!, onRetry: _loadFoods)
                : RefreshIndicator(
                    color: PRIMARY,
                    onRefresh: () => _loadFoods(silent: true),
                    child: foods.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: 100.h),
                              _emptyState(),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.only(bottom: 16.h),
                            itemCount: foods.length,
                            separatorBuilder: (_, __) => SizedBox(height: 8.h),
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
        hintText: _personalOnly ? 'Search your foods' : 'Search foods',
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

  /// "All foods" / "Personal" switch.
  Widget _filterTabs() {
    Widget tab(String label, IconData icon, bool selected, VoidCallback onTap) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(vertical: 9.h),
            decoration: BoxDecoration(
              color: selected ? PRIMARY : Colors.transparent,
              borderRadius: BorderRadius.circular(9.r),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15.sp,
                  color: selected ? Colors.white : TEXT_SECONDARY,
                ),
                SizedBox(width: 6.w),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : TEXT_SECONDARY,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(4.r),
      decoration: BoxDecoration(
        color: CONT_BACKGROUND,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      child: Row(
        children: [
          tab(
            'All foods',
            Icons.restaurant_menu_rounded,
            !_personalOnly,
            () => _setPersonalOnly(false),
          ),
          SizedBox(width: 4.w),
          tab(
            'Personal',
            Icons.person_outline_rounded,
            _personalOnly,
            () => _setPersonalOnly(true),
          ),
        ],
      ),
    );
  }

  Widget _foodTile(Food food) {
    final macros = food.macros;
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
                        'per 100g',
                        style: TextStyle(color: TEXT_TERTIARY, fontSize: 10.sp),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // App default foods are shared and can't be deleted.
            if (food.isDefault)
              Container(
                margin: EdgeInsets.symmetric(horizontal: 8.w),
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: SURFACE,
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(color: BORDER_PRIMARY),
                ),
                child: Text(
                  'Default',
                  style: TextStyle(color: TEXT_TERTIARY, fontSize: 10.sp),
                ),
              )
            else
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
    final String message;
    if (_query.isNotEmpty) {
      message = 'No foods match "$_query".';
    } else if (_personalOnly) {
      message =
          "You haven't created any foods yet.\n"
          'Foods you add or create with AI show up here.';
    } else {
      message = 'No foods in your library yet.';
    }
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
