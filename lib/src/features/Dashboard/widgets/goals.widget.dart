import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/models/userGoal.model.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';

class GoalsWidget extends StatefulWidget {
  final User user;
  final Function()? onUpdate;
  const GoalsWidget({super.key, required this.user, this.onUpdate});
  @override
  State<GoalsWidget> createState() => _GoalsWidgetState();
}

class _GoalsWidgetState extends State<GoalsWidget> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController targetWeight;
  late TextEditingController targetSteps;
  late TextEditingController caloricBurn;
  late TextEditingController caloricLimit;
  final userService = locator<UserService>();
  final userGoalService = locator<UserGoalsService>();
  bool formChanged = false;
  UserGoal? _goal;
  UserGoal get goal => _goal!;

  /// Goals can't change while a journey is active.
  bool isLocked = false;
  bool _loading = true;
  Object? _loadError;

  final elevatedButtonDecor = ElevatedButton.styleFrom(
    backgroundColor: SURFACE,
    elevation: 0,
    minimumSize: Size(double.infinity, 40.h),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
  );

  InputDecoration getInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: CONT_BACKGROUND,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: PRIMARY, width: 0.5.w),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: PRIMARY, width: 0.5.w),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: PRIMARY, width: 1.w),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: Colors.red, width: 0.5.w),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: Colors.red, width: 1.w),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    targetWeight = TextEditingController();
    targetSteps = TextEditingController();
    caloricLimit = TextEditingController();
    caloricBurn = TextEditingController();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        userGoalService.getActiveGoal(),
        userGoalService.isGoalLocked(),
      ]);
      _goal = results[0] as UserGoal;
      isLocked = results[1] as bool;
      updateFormUi(widget.user);
    } catch (e) {
      _loadError = e;
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    targetWeight.dispose();
    targetSteps.dispose();
    caloricLimit.dispose();
    caloricBurn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return SizedBox(height: 200.h, child: const Center(child: LoadingPage()));
    }
    if (_loadError != null || _goal == null) {
      return SizedBox(
        height: 220.h,
        child: ErrorRetryView(error: _loadError ?? 'error', onRetry: _load),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: CONT_BACKGROUND,
        borderRadius: BorderRadius.circular(8.r),
      ),
      width: double.infinity,
      child: Form(
        onChanged: () {
          setState(() {
            formChanged = true;
          });
        },
        key: _formKey,
        child: Padding(
          padding: EdgeInsets.all(16.0.w),
          child: Column(
            children: [
              Row(
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 8.0.h, bottom: 8.0.h),
                    child: Text(
                      'Goals',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              if (isLocked)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Locked while a journey is in progress',
                    style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(top: 16.h, bottom: 16.h),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            enabled: !isLocked,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d*'),
                              ),
                            ],
                            validator: (value) {
                              return validateWeight(value);
                            },
                            decoration: getInputDecoration("Target Weight"),
                            controller: targetWeight,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: TextFormField(
                            enabled: !isLocked,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d*'),
                              ),
                            ],
                            decoration: getInputDecoration("Calorie burn"),
                            controller: caloricBurn,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20.h),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            enabled: !isLocked,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: getInputDecoration("Target steps"),
                            controller: targetSteps,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    if (!formChanged)
                      Material(
                        color: SURFACE,
                        borderRadius: BorderRadius.circular(8.r),
                        child: InkWell(
                          child: Padding(
                            padding: EdgeInsets.all(8.0.w),
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  color: TEXT_PRIMARY,
                                  fontWeight: FontWeight.w400,
                                  height: 1.5,
                                ), // default style
                                children: [
                                  TextSpan(text: 'Your maintenance '),
                                  TextSpan(
                                    text:
                                        '${_maintenance().round()}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ), // bold word
                                  ),
                                  TextSpan(
                                    text: ' , you will reach your goal in ',
                                  ),
                                  TextSpan(
                                    text:
                                        '${_daysToReach()} days',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ), // another bold word
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    SizedBox(height: 10.h),
                    AnimatedContainer(
                      duration: Duration(milliseconds: 500),
                      curve: Curves.easeInOut,
                      height: formChanged ? 60.h : 0,
                      width: double.infinity,
                      child: Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                _handleUpdate(context);
                              },
                              style: elevatedButtonDecor,
                              child: Text('Update'),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                _handleRecommended();
                              },
                              style: elevatedButtonDecor,
                              child: Text('Suggest'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  validateWeight(String? value) {
    double weight = double.tryParse(value ?? '0') ?? 0;
    if (weight < minimumHumanWeightInKg || weight > maximumHumanWeightInKg) {
      return 'Invalid weight';
    }
  }

  Future<void> _handleUpdate(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;
    final saved = await runWithLoader(
      context,
      () => userGoalService.saveGoal(
        stepGoal: int.tryParse(targetSteps.text) ?? goal.stepGoal,
        targetWeight: double.tryParse(targetWeight.text) ?? goal.targetWeight,
        caloricChangeGoal:
            double.tryParse(caloricBurn.text) ?? goal.caloricChangeGoal,
      ),
      message: 'Saving goals',
    );
    if (saved == null || !mounted) return;
    _goal = saved;
    _afterSave();
  }

  Future<void> _handleRecommended() async {
    final saved = await runWithLoader(
      context,
      () => userGoalService.resetGoals(),
      message: 'Saving recommended goals',
    );
    if (saved == null || !mounted) return;
    _goal = saved;
    _afterSave();
  }

  void _afterSave() {
    updateFormUi(widget.user);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Goals updated successfully!'),
        showCloseIcon: true,
      ),
    );
    setState(() => formChanged = false);
    widget.onUpdate?.call();
  }

  /// Days to reach the target weight at the goal's daily calorie change;
  /// "—" for maintenance (no change to make).
  String _daysToReach() {
    if (goal.caloricChangeGoal <= 0) return '—';
    final days = userGoalService.getDaysToReachWeightTarget(widget.user, goal);
    return '$days';
  }

  /// Maintenance at the goal's step count, before any food (as it was when
  /// goals were saved).
  double _maintenance() {
    return userGoalService.fetchMaintenanceCalories(
      widget.user,
      MacroNutrients(0, 0, 0, 0, 0),
      steps: goal.stepGoal,
    );
  }

  void updateFormUi(User user) {
    targetWeight.text = goal.targetWeight.toString();
    caloricLimit.text = userGoalService
        .getCalorieTarget(user, goal, _maintenance())
        .round()
        .toString();
    targetSteps.text = goal.stepGoal.toString();
    caloricBurn.text = goal.caloricChangeGoal.round().toString();
  }
}
