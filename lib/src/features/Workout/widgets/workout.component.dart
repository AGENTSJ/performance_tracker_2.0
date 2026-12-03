import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/pages/workoutDetails.page.dart';
import 'package:performance_tracker/src/features/Workout/widgets/setDetails.component.dart';

/// A workout in today's list. Collapsed it is a single row; expanded it also
/// shows the workout's sets (same table as the details page) so they can be
/// tracked in place. Tapping the header toggles; the gear opens the details.
class WorkoutComponent extends StatefulWidget {
  final Workout workout;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  /// Called with true when the workout was deleted from its details page.
  final ValueChanged<bool> onUpdated;

  /// Index in an enclosing ReorderableListView; when set, long-pressing the
  /// header drags the workout to a new position.
  final int? reorderIndex;

  const WorkoutComponent({
    super.key,
    required this.workout,
    required this.expanded,
    required this.onToggle,
    required this.onRemove,
    required this.onUpdated,
    this.reorderIndex,
  });

  @override
  State<WorkoutComponent> createState() => WorkoutComponentState();
}

class WorkoutComponentState extends State<WorkoutComponent> {
  /// Bumped when the workout may have changed elsewhere (details page, reload)
  /// so the set rows rebuild from it instead of keeping stale input state.
  int _setsVersion = 0;

  @override
  void didUpdateWidget(covariant WorkoutComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workout, widget.workout)) _setsVersion++;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SURFACE2,
      borderRadius: BorderRadius.circular(8.r),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _reorderable(InkWell(onTap: widget.onToggle, child: _header())),
            if (widget.expanded) ...[
              Divider(height: 1, thickness: 1, color: BORDER_SECONDARY),
              SetDetailsComponent(
                key: ValueKey(_setsVersion),
                workout: widget.workout,
                onSetUpdated: (_) => refreshState(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _reorderable(Widget child) {
    final index = widget.reorderIndex;
    if (index == null) return child;
    return ReorderableDelayedDragStartListener(index: index, child: child);
  }

  Widget _header() {
    return Padding(
      padding: EdgeInsets.fromLTRB(15.w, 9.h, 6.w, 9.h),
      child: Row(
        children: [
          Container(
            height: 30.h,
            width: 30.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: TEXT_SECONDARY),
            ),
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(right: 3.5.w),
                child: Icon(
                  FontAwesomeIcons.dumbbell,
                  color: TEXT_SECONDARY,
                  size: 14.sp,
                ),
              ),
            ),
          ),
          SizedBox(width: 20.w),
          Expanded(
            child: Text(
              widget.workout.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17.sp),
            ),
          ),
          IconButton(
            tooltip: 'Workout details',
            visualDensity: VisualDensity.compact,
            onPressed: handleGoToWorkOutDetails,
            icon: Icon(
              FontAwesomeIcons.gear,
              size: 16.sp,
              color: TEXT_SECONDARY,
            ),
          ),
          IconButton(
            tooltip: 'Remove from today',
            visualDensity: VisualDensity.compact,
            onPressed: widget.onRemove,
            style: ElevatedButton.styleFrom(backgroundColor: SURFACE),
            icon: Icon(
              FontAwesomeIcons.xmark,
              size: 18.sp,
              color: TEXT_SECONDARY,
            ),
          ),
          AnimatedRotation(
            turns: widget.expanded ? 0.5 : 0,
            duration: const Duration(milliseconds: 200),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 6.w),
              child: Icon(
                FontAwesomeIcons.chevronDown,
                size: 13.sp,
                color: TEXT_TERTIARY,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> handleGoToWorkOutDetails() async {
    final removed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            WorkoutDetailsPage(workout: widget.workout, isCreateMode: false),
      ),
    );
    if (!mounted) return;
    if (removed == true) {
      widget.onUpdated(true);
      return;
    }
    // Sets may have been tracked, added or removed on the details page.
    setState(() => _setsVersion++);
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }
}
