import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Workout/models/routine.model.dart';
import 'package:performance_tracker/src/features/Workout/services/workout.service.dart';
import 'package:performance_tracker/src/features/Workout/widgets/percentDropCard.component.dart';

/// Per-workout settings, opened from the gear on the workout details page.
/// Changes are saved straight to [workout], so the details page only needs to
/// rebuild when this page closes.
class WorkoutSettingsPage extends StatefulWidget {
  final Workout workout;
  const WorkoutSettingsPage({super.key, required this.workout});

  @override
  State<WorkoutSettingsPage> createState() => _WorkoutSettingsPageState();
}

class _WorkoutSettingsPageState extends State<WorkoutSettingsPage> {
  final workoutService = locator<WorkoutService>();

  /// [percentDrop] null resets the workout to the default drop per set.
  Future<void> handlePercentDropChanged(double? percentDrop) async {
    await runWithLoader(
      context,
      () => workoutService.setPercentDrop(widget.workout, percentDrop),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          foregroundColor: TEXT_PRIMARY,
          backgroundColor: BACKGROUND,
          title: const Text('Workout Settings'),
          scrolledUnderElevation: 0,
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.all(14.0.w),
          child: Column(
            children: [
              PercentDropCard(
                workout: widget.workout,
                onChanged: handlePercentDropChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
