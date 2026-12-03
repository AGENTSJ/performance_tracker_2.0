import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/features/Dashboard/pages/journeyManagement.page.dart';
import 'package:performance_tracker/src/features/Nutrition/pages/foodManagement.page.dart';

/// The tabs of [DataManagementPage], in order.
enum DataManagementTab { food, journey }

/// The user's own data in one place: the food library and journeys, each in
/// its own tab.
class DataManagementPage extends StatelessWidget {
  /// The tab the page opens on.
  final DataManagementTab initialTab;
  const DataManagementPage({super.key, this.initialTab = DataManagementTab.food});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: DataManagementTab.values.length,
      initialIndex: initialTab.index,
      child: Scaffold(
        backgroundColor: BACKGROUND,
        appBar: AppBar(
          foregroundColor: TEXT_PRIMARY,
          title: const Text('Data Management'),
          backgroundColor: BACKGROUND,
          scrolledUnderElevation: 0,
          bottom: TabBar(
            labelColor: PRIMARY,
            unselectedLabelColor: TEXT_SECONDARY,
            indicatorColor: PRIMARY,
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: BORDER_SECONDARY,
            labelStyle: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(icon: Icon(Icons.restaurant_menu_rounded), text: 'Food'),
              Tab(icon: Icon(Icons.flag_rounded), text: 'Journey'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [FoodManagementView(), JourneyManagementView()],
        ),
      ),
    );
  }
}
