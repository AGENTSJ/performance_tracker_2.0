import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/log.model.dart';
import 'package:performance_tracker/core/services/log.service.dart';

/// The app's logs, newest first, with a level filter. A sliver, so it can sit
/// in a [CustomScrollView] under other content and build its rows lazily.
class LogsSliver extends StatefulWidget {
  /// Shows only this entity's logs; null shows all of them.
  final String? filterByEntityId;

  const LogsSliver({super.key, this.filterByEntityId});

  @override
  State<LogsSliver> createState() => _LogsSliverState();
}

class _LogsSliverState extends State<LogsSliver> {
  final LogService logService = locator<LogService>();
  String _selectedLevel = 'all';
  static const _levels = ['all', 'info', 'success', 'warning', 'error'];

  List<LogModel> _logs() {
    var logs = widget.filterByEntityId != null
        ? logService.getLogsByEntityId(widget.filterByEntityId!)
        : logService.getAllLogs();
    if (_selectedLevel != 'all') {
      logs = logs.where((log) => log.level == _selectedLevel).toList();
    }
    return logs;
  }

  @override
  Widget build(BuildContext context) {
    final logs = _logs();
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _header()),
        SliverToBoxAdapter(child: _levelFilter()),
        SliverToBoxAdapter(child: SizedBox(height: 10.h)),
        if (logs.isEmpty)
          SliverToBoxAdapter(child: _emptyState())
        else
          SliverList.separated(
            itemCount: logs.length,
            separatorBuilder: (_, __) => SizedBox(height: 6.h),
            itemBuilder: (context, i) => _LogTile(log: logs[i]),
          ),
      ],
    );
  }

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.filterByEntityId != null
                    ? 'Logs · ${widget.filterByEntityId}'
                    : 'Activity logs',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                  color: TEXT_PRIMARY,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                'Kept for ${LogService.retention.inDays} days',
                style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
              ),
            ],
          ),
        ),
        IconButton(
          icon: Icon(Icons.refresh_rounded, color: TEXT_SECONDARY),
          onPressed: () => setState(() {}),
          tooltip: 'Refresh logs',
        ),
        IconButton(
          icon: Icon(Icons.delete_sweep_outlined, color: TEXT_SECONDARY),
          onPressed: _showClearDialog,
          tooltip: 'Clear logs',
        ),
      ],
    );
  }

  Widget _levelFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final level in _levels)
            Padding(
              padding: EdgeInsets.only(right: 6.w),
              child: _levelChip(level),
            ),
        ],
      ),
    );
  }

  Widget _levelChip(String level) {
    final selected = _selectedLevel == level;
    final color = level == 'all' ? PRIMARY : _levelColor(level);
    return GestureDetector(
      onTap: () => setState(() => _selectedLevel = level),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.14) : SURFACE2,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: selected ? color : BORDER_PRIMARY),
        ),
        child: Text(
          level[0].toUpperCase() + level.substring(1),
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w600,
            color: selected ? color : TEXT_SECONDARY,
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 40.h),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined, size: 40.sp, color: TEXT_TERTIARY),
          SizedBox(height: 10.h),
          Text(
            _selectedLevel == 'all'
                ? 'No logs yet'
                : 'No $_selectedLevel logs',
            style: TextStyle(color: TEXT_TERTIARY, fontSize: 13.sp),
          ),
        ],
      ),
    );
  }

  void _showClearDialog() async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CONT_BACKGROUND,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('Clear logs', style: TextStyle(color: TEXT_PRIMARY)),
        content: Text(
          'Are you sure you want to clear all logs?',
          style: TextStyle(color: TEXT_SECONDARY, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Clear', style: TextStyle(color: ACCENT)),
          ),
        ],
      ),
    );
    if (clear != true) return;
    if (widget.filterByEntityId != null) {
      await logService.removeLogsByEntityId(widget.filterByEntityId!);
    } else {
      await logService.clearAllLogs();
    }
    if (mounted) setState(() {});
  }
}

Color _levelColor(String level) {
  switch (level) {
    case 'success':
      return Colors.green;
    case 'warning':
      return Colors.orange;
    case 'error':
      return Colors.red;
    case 'info':
    default:
      return Colors.blue;
  }
}

class _LogTile extends StatelessWidget {
  final LogModel log;

  const _LogTile({required this.log});

  IconData _levelIcon() {
    switch (log.level) {
      case 'success':
        return Icons.check_circle_outline_rounded;
      case 'warning':
        return Icons.warning_amber_rounded;
      case 'error':
        return Icons.error_outline_rounded;
      case 'info':
      default:
        return Icons.info_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _levelColor(log.level);
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      padding: EdgeInsets.all(10.r),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(6.r),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(_levelIcon(), color: color, size: 15.sp),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      log.level.toUpperCase(),
                      style: TextStyle(
                        color: color,
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      log.entityId,
                      style: TextStyle(color: TEXT_SECONDARY, fontSize: 10.sp),
                    ),
                    const Spacer(),
                    Text(
                      '${log.formattedDate}  ${log.formattedTime}',
                      style: TextStyle(color: TEXT_TERTIARY, fontSize: 10.sp),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  log.message,
                  style: TextStyle(
                    fontSize: 13.sp,
                    height: 1.35,
                    color: TEXT_PRIMARY,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
