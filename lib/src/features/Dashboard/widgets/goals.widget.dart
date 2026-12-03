import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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

/// The user's active goal: target weight, daily calorie change and step
/// goal, with what they add up to (maintenance, daily calorie target and days
/// to the target weight), previewed live while editing.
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
  final userService = locator<UserService>();
  final userGoalService = locator<UserGoalsService>();
  bool formChanged = false;
  UserGoal? _goal;
  UserGoal get goal => _goal!;

  /// Goals can't change while a journey is active.
  bool isLocked = false;
  bool _loading = true;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    targetWeight = TextEditingController();
    targetSteps = TextEditingController();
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
      updateFormUi();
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
    caloricBurn.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Derived numbers (from the form, so they preview edits before saving)
  // ---------------------------------------------------------------------------

  /// The goal as currently typed in the form.
  UserGoal get _draft => UserGoal(
    id: goal.id,
    stepGoal: int.tryParse(targetSteps.text) ?? goal.stepGoal,
    targetWeight: double.tryParse(targetWeight.text) ?? goal.targetWeight,
    caloricChangeGoal:
        double.tryParse(caloricBurn.text) ?? goal.caloricChangeGoal,
    createdAt: goal.createdAt,
  );

  /// Maintenance at the goal's step count, before any food.
  double _maintenance(UserGoal g) => userGoalService.fetchMaintenanceCalories(
    widget.user,
    MacroNutrients(0, 0, 0, 0, 0),
    steps: g.stepGoal,
  );

  /// Days to reach the target weight, or null when there is nothing to
  /// reach at the goal's pace (maintenance or no daily change).
  int? _daysToReach(UserGoal g, JourneyMode mode) {
    if (mode == JourneyMode.maintenance || g.caloricChangeGoal <= 0) {
      return null;
    }
    return userGoalService.getDaysToReachWeightTarget(widget.user, g);
  }

  /// 12345 -> "12,345".
  String _fmt(num n) => n.round().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  /// 72.0 -> "72", 72.5 -> "72.5".
  String _fmtKg(double kg) =>
      kg == kg.roundToDouble() ? kg.round().toString() : kg.toStringAsFixed(1);

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  String? validateWeight(String? value) {
    double weight = double.tryParse(value ?? '0') ?? 0;
    if (weight < minimumHumanWeightInKg || weight > maximumHumanWeightInKg) {
      return 'Invalid weight';
    }
    return null;
  }

  Future<void> _handleUpdate(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;
    final draft = _draft;
    final saved = await runWithLoader(
      context,
      () => userGoalService.saveGoal(
        stepGoal: draft.stepGoal,
        targetWeight: draft.targetWeight,
        caloricChangeGoal: draft.caloricChangeGoal,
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

  /// Puts the saved goal back in the form.
  void _discard() {
    FocusScope.of(context).unfocus();
    updateFormUi();
    setState(() => formChanged = false);
  }

  void _afterSave() {
    updateFormUi();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Goals updated successfully!'),
        showCloseIcon: true,
      ),
    );
    setState(() => formChanged = false);
    widget.onUpdate?.call();
  }

  void updateFormUi() {
    targetWeight.text = _fmtKg(goal.targetWeight);
    targetSteps.text = goal.stepGoal.toString();
    caloricBurn.text = goal.caloricChangeGoal.round().toString();
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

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

    final draft = _draft;
    final mode = userGoalService.getJourneyMode(widget.user, draft);
    final maintenance = _maintenance(draft);
    final days = _daysToReach(draft, mode);

    return Container(
      decoration: BoxDecoration(
        color: CONT_BACKGROUND,
        borderRadius: BorderRadius.circular(8.r),
      ),
      width: double.infinity,
      child: Form(
        onChanged: () => setState(() => formChanged = true),
        key: _formKey,
        child: Padding(
          padding: EdgeInsets.all(14.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(mode),
              if (isLocked) ...[SizedBox(height: 12.h), _lockedBanner()],
              SizedBox(height: 14.h),
              _weightJourney(draft.targetWeight, mode),
              SizedBox(height: 12.h),
              Row(
                children: [
                  Expanded(
                    child: _stat(
                      'Maintenance',
                      _fmt(maintenance),
                      'kcal / day',
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _stat(
                      'Goal in',
                      days == null ? '—' : _fmt(days),
                      days == null ? 'maintaining' : 'days',
                      highlight: true,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 18.h),
              _field(
                controller: targetWeight,
                label: 'Target weight',
                suffix: 'kg',
                icon: Icons.monitor_weight_outlined,
                decimal: true,
                validator: validateWeight,
              ),
              SizedBox(height: 12.h),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      controller: caloricBurn,
                      label: switch (mode) {
                        JourneyMode.cut => 'Daily deficit',
                        JourneyMode.bulk => 'Daily surplus',
                        JourneyMode.maintenance => 'Daily change',
                      },
                      suffix: 'kcal',
                      icon: Icons.local_fire_department_outlined,
                      decimal: true,
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: _field(
                      controller: targetSteps,
                      label: 'Daily steps',
                      suffix: 'steps',
                      icon: Icons.directions_walk_rounded,
                      decimal: false,
                    ),
                  ),
                ],
              ),
              if (!isLocked) ...[SizedBox(height: 14.h), _actions()],
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(JourneyMode mode) {
    final (String label, IconData icon) = switch (mode) {
      JourneyMode.cut => ('Cut', Icons.trending_down_rounded),
      JourneyMode.bulk => ('Bulk', Icons.trending_up_rounded),
      JourneyMode.maintenance => ('Maintain', Icons.balance_rounded),
    };
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(9.r),
          decoration: BoxDecoration(
            color: PRIMARY.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(Icons.track_changes_rounded, color: PRIMARY, size: 18.sp),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Goals',
                style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w500),
              ),
              SizedBox(height: 2.h),
              Text(
                'What you are working towards',
                style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
              ),
            ],
          ),
        ),
        _pill(label, icon, PRIMARY),
      ],
    );
  }

  Widget _lockedBanner() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: TEXT_SECONDARY.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, size: 16.sp, color: TEXT_SECONDARY),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              'Locked while a journey is in progress',
              style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
            ),
          ),
        ],
      ),
    );
  }

  /// "Now 78 kg → Target 72 kg" with the difference.
  Widget _weightJourney(double targetKg, JourneyMode mode) {
    final diff = targetKg - widget.user.weight;
    final diffLabel = mode == JourneyMode.maintenance
        ? 'Hold steady'
        : '${diff > 0 ? '+' : '−'}${_fmtKg(diff.abs())} kg';

    Widget end(String caption, String value, CrossAxisAlignment align) =>
        Column(
          crossAxisAlignment: align,
          children: [
            Text(
              caption,
              style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
            ),
            SizedBox(height: 2.h),
            Text(
              value,
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.w700,
                color: TEXT_PRIMARY,
              ),
            ),
          ],
        );

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            PRIMARY.withValues(alpha: 0.10),
            PRIMARY.withValues(alpha: 0.02),
          ],
        ),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        children: [
          end(
            'Now',
            '${_fmtKg(widget.user.weight)} kg',
            CrossAxisAlignment.start,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  diffLabel,
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: PRIMARY,
                  ),
                ),
                SizedBox(height: 2.h),
                Row(
                  children: [
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Container(
                        height: 2.h,
                        color: PRIMARY.withValues(alpha: 0.35),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 10.sp,
                      color: PRIMARY.withValues(alpha: 0.6),
                    ),
                    SizedBox(width: 12.w),
                  ],
                ),
              ],
            ),
          ),
          end(
            'Target',
            '${_fmtKg(targetKg)} kg',
            CrossAxisAlignment.end,
          ),
        ],
      ),
    );
  }

  Widget _stat(
    String label,
    String value,
    String unit, {
    bool highlight = false,
  }) {
    final color = highlight ? PRIMARY : TEXT_PRIMARY;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: highlight ? PRIMARY.withValues(alpha: 0.08) : SURFACE,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(
          color: highlight ? PRIMARY.withValues(alpha: 0.35) : BORDER_PRIMARY,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
          ),
          SizedBox(height: 4.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          Text(
            unit,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.sp, color: TEXT_TERTIARY),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String suffix,
    required IconData icon,
    required bool decimal,
    String? Function(String?)? validator,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.r),
          borderSide: BorderSide(color: color, width: width),
        );
    return TextFormField(
      enabled: !isLocked,
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [
        decimal
            ? FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))
            : FilteringTextInputFormatter.digitsOnly,
      ],
      validator: validator,
      style: TextStyle(fontSize: 14.sp, color: TEXT_PRIMARY),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: TEXT_SECONDARY, fontSize: 13.sp),
        prefixIcon: Icon(icon, size: 18.sp, color: TEXT_SECONDARY),
        suffixText: suffix,
        suffixStyle: TextStyle(color: TEXT_TERTIARY, fontSize: 12.sp),
        filled: true,
        fillColor: isLocked ? SURFACE.withValues(alpha: 0.5) : SURFACE,
        isDense: true,
        // Right padding keeps the unit (kg / kcal / steps) off the border;
        // the prefix icon already spaces the left side.
        contentPadding: EdgeInsets.fromLTRB(0, 14.h, 14.w, 14.h),
        border: border(BORDER_PRIMARY),
        enabledBorder: border(BORDER_PRIMARY),
        disabledBorder: border(BORDER_SECONDARY),
        focusedBorder: border(PRIMARY, 1.4),
        errorBorder: border(Colors.redAccent),
        focusedErrorBorder: border(Colors.redAccent, 1.4),
      ),
    );
  }

  /// Save / discard once edited; the recommended goals are always on offer.
  Widget _actions() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8.r),
    );
    return Column(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          child: formChanged
              ? Padding(
                  padding: EdgeInsets.only(bottom: 8.h),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _discard,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: TEXT_PRIMARY,
                            side: BorderSide(color: BORDER_PRIMARY),
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: shape,
                          ),
                          child: const Text('Discard'),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => _handleUpdate(context),
                          icon: Icon(Icons.check_rounded, size: 18.sp),
                          label: const Text('Save goals'),
                          style: FilledButton.styleFrom(
                            backgroundColor: PRIMARY,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: shape,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: _handleRecommended,
            icon: Icon(FontAwesomeIcons.wandMagicSparkles, size: 14.sp),
            label: const Text('Use recommended goals'),
            style: TextButton.styleFrom(
              foregroundColor: PRIMARY,
              backgroundColor: PRIMARY.withValues(alpha: 0.08),
              padding: EdgeInsets.symmetric(vertical: 11.h),
              shape: shape,
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(String label, IconData icon, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: color),
          SizedBox(width: 4.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
