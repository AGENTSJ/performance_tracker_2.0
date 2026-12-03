import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/app_select.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';

class AddVolumeDialog extends StatefulWidget {
  const AddVolumeDialog({super.key});

  @override
  State<AddVolumeDialog> createState() => _AddVolumeDialogState();
}

class _AddVolumeDialogState extends State<AddVolumeDialog> {
  final volController = TextEditingController();

  String? selectedMuscle = TRAINABLE_MUSCLES[0];

  @override
  void dispose() {
    volController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle = TextStyle(
      fontSize: 12.sp,
      fontWeight: FontWeight.w600,
      color: TEXT_SECONDARY,
    );
    return Dialog(
      backgroundColor: SURFACE2,
      insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      child: Padding(
        padding: EdgeInsets.all(20.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.r),
                  decoration: BoxDecoration(
                    color: PRIMARY.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    FontAwesomeIcons.dumbbell,
                    size: 16.sp,
                    color: PRIMARY,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Volume',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w700,
                          color: TEXT_PRIMARY,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Log sets for a muscle group',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: TEXT_SECONDARY,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 22.h),
            // Muscle group field
            Text('Muscle group', style: labelStyle),
            SizedBox(height: 8.h),
            AppSelect<String>(
              value: selectedMuscle,
              hint: 'Select a muscle group',
              menuMaxHeight: 280.h,
              items: [
                for (final muscle in TRAINABLE_MUSCLES)
                  AppSelectItem(value: muscle, label: muscle),
              ],
              onChanged: (String? newValue) {
                setState(() {
                  selectedMuscle = newValue;
                });
              },
            ),
            SizedBox(height: 16.h),
            // Volume field
            Text('Volume (sets)', style: labelStyle),
            SizedBox(height: 8.h),
            Container(
              decoration: BoxDecoration(
                color: SURFACE,
                border: Border.all(color: BORDER_PRIMARY),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: TextField(
                controller: volController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: TextStyle(color: TEXT_PRIMARY, fontSize: 15.sp),
                decoration: InputDecoration(
                  hintText: 'e.g. 1',
                  hintStyle: TextStyle(color: TEXT_SECONDARY),
                  border: OutlineInputBorder(borderSide: BorderSide.none),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 14.h,
                  ),
                ),
              ),
            ),
            SizedBox(height: 24.h),
            // Actions
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        side: BorderSide(color: BORDER_PRIMARY),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: TEXT_SECONDARY,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      final volume = double.tryParse(volController.text.trim());
                      // A volume is a share of a set: above 0, at most 100.
                      if (volume == null || volume <= 0 || volume > 100) {
                        Fluttertoast.showToast(
                          msg: 'Volume must be more than 0 and at most 100',
                        );
                        return;
                      }
                      final vol = WorkoutVolume(
                        muscleName: selectedMuscle ?? TRAINABLE_MUSCLES[0],
                        volume: volume,
                      );
                      Navigator.of(context).pop(vol);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PRIMARY,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      'Add',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
