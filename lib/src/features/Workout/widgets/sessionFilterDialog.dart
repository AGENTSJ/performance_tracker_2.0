import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/src/components/app_select.dart';

/// Narrows past sessions to a year, a month of that year, or one date. A
/// [day] needs a [month].
class SessionFilter {
  final int year;
  final int? month;
  final int? day;

  const SessionFilter({required this.year, this.month, this.day})
    : assert(day == null || month != null);

  /// Whether [date] falls in this filter's year, month and day.
  bool matches(DateTime date) =>
      date.year == year &&
      (month == null || date.month == month) &&
      (day == null || date.day == day);
}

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

  /// The month and day selects use 0 for "any" (null in the filter).
  static const _any = 0;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: SURFACE2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      title: Text(
        'Filter workouts',
        style: TextStyle(
          fontSize: 18.sp,
          fontWeight: FontWeight.w700,
          color: TEXT_PRIMARY,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field(
            'Year',
            AppSelect<int>(
              value: year,
              items: [
                for (final y in _years) AppSelectItem(value: y, label: '$y'),
              ],
              onChanged: (value) => setState(() {
                year = value ?? year;
                _keepDayValid();
              }),
            ),
          ),
          _field(
            'Month (optional)',
            AppSelect<int>(
              value: month ?? _any,
              items: [
                const AppSelectItem(value: _any, label: 'Any month'),
                for (var m = 1; m <= 12; m++)
                  AppSelectItem(value: m, label: Months.values[m - 1].name),
              ],
              onChanged: (value) => setState(() {
                month = (value == null || value == _any) ? null : value;
                _keepDayValid();
              }),
            ),
          ),
          _field(
            'Day (optional)',
            AppSelect<int>(
              value: month == null ? null : (day ?? _any),
              disabledHint: 'Pick a month first',
              items: month == null
                  ? const []
                  : [
                      const AppSelectItem(value: _any, label: 'Any day'),
                      for (var d = 1; d <= _daysInMonth; d++)
                        AppSelectItem(value: d, label: '$d'),
                    ],
              onChanged: month == null
                  ? null
                  : (value) => setState(
                      () => day = (value == null || value == _any)
                          ? null
                          : value,
                    ),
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
      padding: EdgeInsets.only(bottom: 14.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: TEXT_SECONDARY,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 6.h),
          input,
        ],
      ),
    );
  }
}
