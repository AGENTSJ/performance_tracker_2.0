import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/constants.ui.dart';

/// Accepted weight range, in kg.
const double _minWeight = 0;
const double _maxWeight = 1000;

/// How much the - / + buttons change the weight.
const double _step = 2.5;

/// Asks for a set's weight in kg. [existingWeights] are the workout's current
/// set weights, used to say when the new set repeats one. Returns the weight,
/// or null when cancelled.
Future<double?> showEnterWeightDialog(
  BuildContext context, {
  List<double> existingWeights = const [],
}) {
  return showDialog<double>(
    context: context,
    barrierColor: const Color.fromARGB(87, 90, 90, 90),
    builder: (_) => _EnterWeightDialog(existingWeights: existingWeights),
  );
}

class _EnterWeightDialog extends StatefulWidget {
  final List<double> existingWeights;
  const _EnterWeightDialog({required this.existingWeights});

  @override
  State<_EnterWeightDialog> createState() => _EnterWeightDialogState();
}

class _EnterWeightDialogState extends State<_EnterWeightDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double? get _weight => double.tryParse(_controller.text.trim());

  bool get _isValid {
    final w = _weight;
    return w != null && w >= _minWeight && w <= _maxWeight;
  }

  /// Shown under the input once something is typed.
  String? get _message {
    if (_controller.text.trim().isEmpty) return null;
    final w = _weight;
    if (w == null) return 'Enter a number';
    if (w < _minWeight || w > _maxWeight) {
      return 'Weight must be ${_fmt(_minWeight)} to ${_fmt(_maxWeight)} kg';
    }
    return null;
  }

  bool get _repeatsExisting {
    final w = _weight;
    return w != null && widget.existingWeights.contains(w);
  }

  static String _fmt(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  void _nudge(double delta) {
    final next = ((_weight ?? 0) + delta).clamp(_minWeight, _maxWeight);
    _controller.value = TextEditingValue(
      text: _fmt(next.toDouble()),
      selection: TextSelection.collapsed(offset: _fmt(next.toDouble()).length),
    );
    setState(() {});
  }

  void _submit() {
    if (!_isValid) return;
    Navigator.of(context).pop(_weight);
  }

  @override
  Widget build(BuildContext context) {
    final error = _message;
    return Dialog(
      backgroundColor: SURFACE2,
      insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      // Scrolls when large system fonts make it taller than the screen.
      child: SingleChildScrollView(
        padding: EdgeInsets.all(20.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.r),
                  decoration: BoxDecoration(
                    color: PRIMARY.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    FontAwesomeIcons.weightHanging,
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
                        'New set',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w700,
                          color: TEXT_PRIMARY,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Enter the weight you lift for this set',
                        style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 22.h),
            Row(
              children: [
                _stepButton(Icons.remove_rounded, () => _nudge(-_step)),
                SizedBox(width: 10.w),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: SURFACE,
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(
                        color: error != null ? ACCENT : BORDER_PRIMARY,
                      ),
                    ),
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}'),
                        ),
                      ],
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submit(),
                      style: TextStyle(
                        fontSize: 26.sp,
                        fontWeight: FontWeight.w700,
                        color: TEXT_PRIMARY,
                      ),
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: TextStyle(
                          color: TEXT_TERTIARY,
                          fontWeight: FontWeight.w600,
                        ),
                        suffixText: 'kg',
                        suffixStyle: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          color: TEXT_SECONDARY,
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 14.h,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                _stepButton(Icons.add_rounded, () => _nudge(_step)),
              ],
            ),
            SizedBox(height: 8.h),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: 18.h),
              child: error != null
                  ? Text(error, style: TextStyle(fontSize: 12.sp, color: ACCENT))
                  : _repeatsExisting
                  ? Text(
                      'You already have a set at this weight; '
                      'this adds another one.',
                      style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
                    )
                  : null,
            ),
            SizedBox(height: 16.h),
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
                    onPressed: _isValid ? _submit : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PRIMARY,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: PRIMARY.withValues(alpha: 0.35),
                      disabledForegroundColor: Colors.white70,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: const Text(
                      'Add set',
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

  Widget _stepButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: SURFACE,
      borderRadius: BorderRadius.circular(12.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.r),
        onTap: onTap,
        child: Container(
          width: 44.w,
          height: 44.w,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: BORDER_PRIMARY),
          ),
          child: Icon(icon, color: PRIMARY, size: 22.sp),
        ),
      ),
    );
  }
}
