import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/core/services/common.service.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';

class SetDetailRowComponent extends StatefulWidget {
  static final fieldDecor = TextStyle(
    fontSize: 15.sp,
    fontWeight: FontWeight.w400,
  );

  final WorkSet set;
  final bool showTrack;
  final Workout workout;
  final ValueChanged onSetUpdated;
  const SetDetailRowComponent({
    super.key,
    required this.set,
    required this.showTrack,
    required this.workout,
    required this.onSetUpdated,
  });

  @override
  State<SetDetailRowComponent> createState() => SetDetailRowComponentState();
}

class SetDetailRowComponentState extends State<SetDetailRowComponent> {
  var inputDecor = InputDecoration(
    fillColor: SURFACE2,
    filled: true,
    border: OutlineInputBorder(borderSide: BorderSide.none),
    hintText: 'Reps..',
    hintStyle: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
    contentPadding: EdgeInsets.symmetric(vertical: 3.h, horizontal: 0),
  );
  late bool isEnabled;
  var workoutService = locator<WorkoutService>();
  final commonService = locator<CommonService>();
  final trackController = TextEditingController();
  @override
  void initState() {
    super.initState();
    isEnabled = widget.set.enabled;
    setTrackValue();
  }

  void setTrackValue() {
    final now = DateTime.now();
    final today = widget.set.history
        .where((e) => workoutService.isSameDay(e.entryDate, now))
        .lastOrNull;
    if (today != null) {
      trackController.text = today.value.toString();
    }
  }

  bool get isTrackedToday => workoutService.isTrackedToday(widget.set);

  /// True while a save for this row is in flight; shows an inline spinner.
  bool _busy = false;

  Future<void> handleTrack() async {
    var rep = int.tryParse(trackController.text.trim());
    if (_busy) return;
    if (rep == null || rep <= 0 || rep > 1000) {
      Fluttertoast.showToast(msg: "Enter reps between 1 and 1000");
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await workoutService.trackRep(widget.workout, widget.set, rep);
      setTrackValue();
      Fluttertoast.showToast(msg: "Rep tracked");
      widget.onSetUpdated(false);
    } catch (e) {
      showErrorToast(e);
    } finally {
      _busy = false;
      refreshState();
    }
  }

  Future<void> handleClear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final cleared = await workoutService.clearTodayRep(
        widget.workout,
        widget.set,
      );
      if (cleared) {
        trackController.clear();
        Fluttertoast.showToast(msg: "Rep cleared");
        widget.onSetUpdated(false);
      }
    } catch (e) {
      showErrorToast(e);
    } finally {
      _busy = false;
      refreshState();
    }
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  void handleToggleEnable(bool val) async {
    if (_busy) return;
    setState(() {
      isEnabled = val; // optimistic; reverted on failure
      _busy = true;
    });
    try {
      await workoutService.setSetEnabled(widget.workout, widget.set, val);
    } catch (e) {
      isEnabled = widget.set.enabled;
      showErrorToast(e);
    } finally {
      _busy = false;
      refreshState();
    }
    // Keep the parent's "Track" (enabled-only) list in sync.
    widget.onSetUpdated(false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        border: Border(bottom: BorderSide(color: BORDER_SECONDARY)),
        borderRadius: BorderRadius.circular(8.r),
      ),
      height: 40.h,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.0.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                "${widget.set.value}",
                style: SetDetailRowComponent.fieldDecor,
              ),
            ),
            Expanded(
              child: Text(
                "${widget.set.pr}",
                style: SetDetailRowComponent.fieldDecor,
              ),
            ),
            if (widget.showTrack) ...[
              Expanded(
                child: SizedBox(
                  height: 27.h,
                  child: TextField(
                    keyboardType: TextInputType.number,
                    decoration: inputDecor,
                    textAlign: TextAlign.center,
                    style: SetDetailRowComponent.fieldDecor,
                    controller: trackController,
                    // Locked once tracked today; clear it to change the value.
                    readOnly: isTrackedToday || _busy,
                  ),
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_busy)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8.w),
                        child: SizedBox(
                          width: 14.w,
                          height: 14.w,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: PRIMARY,
                          ),
                        ),
                      )
                    else
                    TextButton(
                      onPressed: isTrackedToday ? handleClear : handleTrack,
                      style: ElevatedButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: Size(30.w, 30.h),
                        foregroundColor: isTrackedToday
                            ? const Color.fromARGB(149, 255, 111, 111)
                            : null,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadiusGeometry.circular(4.r))
                      ),
                      child: Icon(
                        isTrackedToday
                            ? FontAwesomeIcons.xmark
                            : FontAwesomeIcons.check,
                        size: 14.w,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    TextButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: Size(20.w, 20.h),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,

                        foregroundColor: const Color.fromARGB(
                          104,
                          255,
                          147,
                          147,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadiusGeometry.circular(4.r),
                        ),
                      ),
                      onPressed: () async {
                        var remove = await showConfirmDialog(
                          context,
                          widget.set.value,
                        );
                        if (remove != null && remove) {
                          handleRemoveSet(widget.set);
                        }
                      },
                      child: Icon(
                        FontAwesomeIcons.trash,
                        size: 12.w,
                        color: const Color.fromARGB(149, 255, 111, 111),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Transform.scale(
                      scale: 0.6,
                      child: Switch(
                        value: isEnabled,
                        onChanged: _busy ? null : handleToggleEnable,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  handleRemoveSet(WorkSet setToRemove) async {
    final removed = await runWithLoader(context, () async {
      await workoutService.removeSet(widget.workout, setToRemove);
      return true;
    });
    if (removed == true) widget.onSetUpdated(true);
  }

  Future<bool?> showConfirmDialog(BuildContext context, double weight) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SURFACE2,
        title: Text("Remove $weight ?"),
        content: Text("Do you really want to delete this item?"),
        actions: [
          TextButton(
            style: ElevatedButton.styleFrom(
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadiusGeometry.circular(8.r),
              ),
            ),
            onPressed: () => Navigator.pop(context, false),
            child: Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadiusGeometry.circular(8.r),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text("Confirm"),
          ),
        ],
      ),
    );
  }
}
