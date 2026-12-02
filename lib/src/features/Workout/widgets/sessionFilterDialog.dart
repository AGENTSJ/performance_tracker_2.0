import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';

/// How many past years the year picker offers, besides the current one.
const _pastYears = 10;

/// "2026", "November 2026" or "5 November 2026".
String sessionFilterLabel(SessionFilter filter) {
  final month = filter.month;
  if (month == null) return '${filter.year}';
  final monthName = Months.values[month - 1].name;
  final day = filter.day;
  if (day == null) return '$monthName ${filter.year}';
  return '$day $monthName ${filter.year}';
}

/// Shows the filter popup for past sessions, starting from [initial]. Returns
/// the filter picked, or null when cancelled.
Future<SessionFilter?> showSessionFilterDialog(
  BuildContext context, {
  SessionFilter? initial,
}) {
  return showDialog<SessionFilter>(
    context: context,
    builder: (context) => _SessionFilterDialog(initial: initial),
  );
}

/// Year is required; month and day are optional, and a day needs a month.
class _SessionFilterDialog extends StatefulWidget {
  final SessionFilter? initial;
  const _SessionFilterDialog({this.initial});

  @override
  State<_SessionFilterDialog> createState() => _SessionFilterDialogState();
}

class _SessionFilterDialogState extends State<_SessionFilterDialog> {
  late int year = widget.initial?.year ?? DateTime.now().year;
  late int? month = widget.initial?.month;
  late int? day = widget.initial?.day;

  List<int> get _years {
    final current = DateTime.now().year;
    final years = [for (var y = current; y >= current - _pastYears; y--) y];
    // Keep an older year that was picked before selectable.
    if (!years.contains(year)) years.add(year);
    return years;
  }

  int get _daysInMonth => DateTime(year, month! + 1, 0).day;

  /// Drops the day when it no longer exists, e.g. 31 after picking April.
  void _keepDayValid() {
    if (month == null || (day != null && day! > _daysInMonth)) day = null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: SURFACE2,
      title: Text('Filter workouts', style: TextStyle(fontSize: 20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field(
            'Year',
            DropdownButton<int>(
              value: year,
              isExpanded: true,
              items: [
                for (final y in _years)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (value) => setState(() {
                year = value!;
                _keepDayValid();
              }),
            ),
          ),
          _field(
            'Month (optional)',
            DropdownButton<int?>(
              value: month,
              isExpanded: true,
              items: [
                const DropdownMenuItem(value: null, child: Text('Any month')),
                for (var m = 1; m <= 12; m++)
                  DropdownMenuItem(
                    value: m,
                    child: Text(Months.values[m - 1].name),
                  ),
              ],
              onChanged: (value) => setState(() {
                month = value;
                _keepDayValid();
              }),
            ),
          ),
          _field(
            'Day (optional)',
            DropdownButton<int?>(
              value: day,
              isExpanded: true,
              hint: Text(month == null ? 'Pick a month first' : 'Any day'),
              disabledHint: Text('Pick a month first'),
              items: month == null
                  ? null
                  : [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Any day'),
                      ),
                      for (var d = 1; d <= _daysInMonth; d++)
                        DropdownMenuItem(value: d, child: Text('$d')),
                    ],
              onChanged: month == null
                  ? null
                  : (value) => setState(() => day = value),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            SessionFilter(year: year, month: month, day: day),
          ),
          child: Text('Apply'),
        ),
      ],
    );
  }

  Widget _field(String label, Widget input) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
          ),
          input,
        ],
      ),
    );
  }
}
