import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/extensions/double_extensions.dart';

/// Today's calories against maintenance. The dashboard loads [day] and
/// [user] and passes them in, so the chart makes no requests of its own.
class CalorieChart extends StatefulWidget {
  final double centerSpace;
  final double lineRadius;
  final Day day;
  final User user;

  const CalorieChart({
    super.key,
    required this.day,
    required this.user,
    this.centerSpace = 80,
    this.lineRadius = 20,
  });

  @override
  _CalorieChartState createState() => _CalorieChartState();
}

class _CalorieChartState extends State<CalorieChart> {
  var commonService = locator<CommonService>();
  var dayService = locator<DayService>();
  MacroNutrients get macroForToday => dayService.getDaysCalories(widget.day);
  double get maintenance =>
      dayService.getMaintenanceCalories(widget.day, widget.user);

  _getCalChartSections() {
    var limit = maintenance;
    double value = commonService.getPercentage(limit, macroForToday.calories);
    return [
      PieChartSectionData(
        value: value,
        color: CALORIE_COLOR,
        radius: widget.lineRadius.r,
        showTitle: false,
      ),
      PieChartSectionData(
        value: (100 - value.clamp(0, 100)),
        color: BORDER_PRIMARY,
        radius: widget.lineRadius.r,
        showTitle: false,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Row(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    PieChart(
                      PieChartData(
                        sections: _getCalChartSections(),
                        centerSpaceRadius: widget.centerSpace.r,
                        startDegreeOffset: -90,
                        sectionsSpace: 0,
                      ),
                    ),
                    Center(
                      child: SizedBox(
                        width: double.infinity,
                        height: double.infinity,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "${macroForToday.calories.safe.round()}",
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.w500,
                                  color: TEXT_SECONDARY,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Icon(
                                FontAwesomeIcons.apple,
                                size: 20.sp,
                                color: CALORIE_COLOR,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
  }
}
