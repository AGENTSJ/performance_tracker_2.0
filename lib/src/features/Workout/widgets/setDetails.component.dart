import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';
import 'package:performance_tracker/src/features/Workout/widgets/setDetailsRow.component.dart';
import 'package:performance_tracker/src/features/Workout/pages/workoutDetails.page.dart';

class SetDetailsComponent extends StatefulWidget {
  final Workout workout;
  final ValueChanged<bool> onSetUpdated;
  const SetDetailsComponent({
    super.key,
    required this.workout,
    required this.onSetUpdated,
  });
  @override
  State<SetDetailsComponent> createState() => SetDetailsComponentState();
}

class SetDetailsComponentState extends State<SetDetailsComponent> {
  bool showTrack = true;
  static final _headingTextDecor = TextStyle(
    fontWeight: FontWeight.w500,
    color: TEXT_SECONDARY,
  );
  var enabledButtonDecor = ElevatedButton.styleFrom(
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    minimumSize: Size(30.w, 30.h),
    backgroundColor: SURFACE,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadiusGeometry.circular(4.r),
    ),
  );
  var disabledButtonDecor = ElevatedButton.styleFrom(
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    minimumSize: Size(30.w, 30.h),
    backgroundColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadiusGeometry.circular(4.r),
    ),
  );
  var workoutService = locator<WorkoutService>();

  /// Sets shown in the "Track" tab — derived live from the workout so it can
  /// never drift out of sync with each set's `enabled` flag.
  List<WorkSet> get enabledSets =>
      widget.workout.sets.where((set) => set.enabled).toList();

  /// Sets are updated in place by WorkoutService; just redraw and let the
  /// parent know (its progress chart and PR depend on them).
  setSets(bool setsUpdated) {
    widget.onSetUpdated(setsUpdated);
    refreshState();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: BORDER_SECONDARY)),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Padding(
              padding: EdgeInsets.all(15.0.r),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      TextButton(
                        onPressed: () {
                          showTrack = true;
                          refreshState();
                        },
                        style: showTrack
                            ? enabledButtonDecor
                            : disabledButtonDecor,
                        child: Text(
                          "Track",
                          style: TextStyle(
                            color: showTrack ? PRIMARY : TEXT_PRIMARY,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          showTrack = false;
                          setSets(false);
                        },
                        style: !showTrack
                            ? enabledButtonDecor
                            : disabledButtonDecor,
                        child: Text(
                          "Status",
                          style: TextStyle(
                            color: !showTrack ? PRIMARY : TEXT_PRIMARY,
                          ),
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: () async {
                      var weight = await showMaterialNumberInput(context);
                      if (weight != null) {
                        await handleAddNewSet(weight);
                      }
                    },
                    style: enabledButtonDecor,
                    child: Icon(Icons.add, size: 20.w),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.workout.sets.isNotEmpty) ...[
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: BORDER_SECONDARY),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 8.0.h,
                        horizontal: 12.r,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  FontAwesomeIcons.weightHanging,
                                  color: TEXT_SECONDARY,
                                  size: 12.w,
                                ),
                                SizedBox(width: 5.w),
                                Expanded(
                                  child: Text(
                                    'Kg',
                                    style: _headingTextDecor,
                                    softWrap: true,
                                    maxLines: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  FontAwesomeIcons.award,
                                  color: TEXT_SECONDARY,
                                  size: 12.w,
                                ),
                                SizedBox(width: 5.w),
                                Expanded(
                                  child: Text(
                                    'Max',
                                    style: _headingTextDecor,
                                    softWrap: true,
                                    maxLines: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (showTrack) ...[
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  Icon(
                                    FontAwesomeIcons.solidCalendarCheck,
                                    color: TEXT_SECONDARY,
                                    size: 12.w,
                                  ),
                                  SizedBox(width: 5.w),
                                  Expanded(
                                    child: Text(
                                      'Today',
                                      style: _headingTextDecor,
                                      textAlign: TextAlign.center,
                                      softWrap: true,
                                      maxLines: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Icon(
                                    FontAwesomeIcons.solidSquareCheck,
                                    color: TEXT_SECONDARY,
                                    size: 12.w,
                                  ),
                                  SizedBox(width: 5.w),
                                  Text(
                                    'Track',
                                    style: _headingTextDecor,
                                    softWrap: true,
                                    maxLines: 1,
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    FontAwesomeIcons.trash,
                                    color: TEXT_SECONDARY,
                                    size: 12.w,
                                  ),
                                  SizedBox(width: 3.w),
                                  Expanded(
                                    child: Text(
                                      'Remove',
                                      style: _headingTextDecor,
                                      textAlign: TextAlign.center,
                                      softWrap: true,
                                      maxLines: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Icon(
                                    FontAwesomeIcons.solidSquareCheck,
                                    color: TEXT_SECONDARY,
                                    size: 12.w,
                                  ),
                                  SizedBox(width: 5.w),
                                  Text(
                                    'Enable',
                                    style: _headingTextDecor,
                                    softWrap: true,
                                    maxLines: 1,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: SURFACE2,
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Column(
                      children: [
                        ...(showTrack ? enabledSets : widget.workout.sets).map(
                          (set) => SetDetailRowComponent(
                            key: ValueKey(set.id),
                            set: set,
                            showTrack: showTrack,
                            workout: widget.workout,
                            onSetUpdated: (value) {
                              setSets(value);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Padding(
                    padding: EdgeInsets.all(12.0.r),
                    child: Material(
                      color: SURFACE2,
                      child: InkWell(
                        onTap: () {},
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: SURFACE2,
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(8.0.w),
                            child: Column(
                              children: [
                                SizedBox(height: 5.h),
                                Icon(
                                  FontAwesomeIcons.faceGrinWink,
                                  color: TEXT_PRIMARY,
                                ),
                                SizedBox(height: 10.h),
                                Text(
                                  "Lets start by adding some sets",
                                  style: TextStyle(color: TEXT_PRIMARY),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> handleAddNewSet(double weight) async {
    if (weight < 0 || weight > 1000) {
      showErrorToast(
        ApiException(code: 'LOCAL', message: 'Weight must be 0 to 1000 kg'),
      );
      return;
    }
    if (widget.workout.sets.any((s) => s.value == weight)) {
      showErrorToast(
        ApiException(code: 'LOCAL', message: 'A $weight kg set already exists'),
      );
      return;
    }
    final added = await runWithLoader(
      context,
      () => workoutService.addSet(widget.workout, weight),
    );
    if (added == null) return;
    widget.onSetUpdated(true);
    refreshState();
  }

  handleGoToWorkOutDetails() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            WorkoutDetailsPage(workout: widget.workout, isCreateMode: false),
      ),
    );
    refreshState();
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  Future<double?> showMaterialNumberInput(BuildContext context) async {
    final controller = TextEditingController();
    return showDialog<double>(
      barrierColor: const Color.fromARGB(87, 90, 90, 90),
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: SURFACE2,
          title: Text('Enter weight in Kg',style: TextStyle(color: TEXT_PRIMARY),),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: 'e.g. 24',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12.w,
                vertical: 10.h,
              ),
            ),
          ),
          actions: [
            TextButton(
              style: ElevatedButton.styleFrom(
                elevation: 0,
                shadowColor: Colors.transparent,
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                elevation: 0,
                shadowColor: Colors.transparent,
              ),
              onPressed: () {
                final input = double.tryParse(controller.text);
                Navigator.of(context).pop(input);
              },
              child: Text('OK'),
            ),
          ],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
        );
      },
    );
  }
}
