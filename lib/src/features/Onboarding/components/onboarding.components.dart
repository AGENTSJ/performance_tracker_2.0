import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:performance_tracker/constants.ui.dart';

/// Text field style shared by the login and profile completion pages.
InputDecoration onboardingInputDecoration(
  String label, {
  String? suffix,
  String? hint,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10.r),
    borderSide: BorderSide(color: BORDER_PRIMARY),
  );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixText: suffix,
    filled: true,
    fillColor: SURFACE2,
    labelStyle: TextStyle(color: TEXT_SECONDARY),
    border: border,
    enabledBorder: border,
    disabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: PRIMARY, width: 1.5),
    ),
  );
}

/// A small grey heading above a group of fields.
class OnboardingSection extends StatelessWidget {
  final String title;
  const OnboardingSection(this.title, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 8.h),
    child: Text(
      title,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: TEXT_SECONDARY,
        fontSize: 13.sp,
      ),
    ),
  );
}

/// The full-width primary button, with a spinner while [busy].
class OnboardingButton extends StatelessWidget {
  final String label;
  final Widget? icon;
  final bool busy;
  final VoidCallback? onPressed;

  const OnboardingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48.h,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: PRIMARY,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
        ),
        onPressed: busy ? null : onPressed,
        child: busy
            ? SpinKitThreeBounce(color: Colors.white, size: 18.sp)
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[icon!, SizedBox(width: 10.w)],
                  Text(label, style: TextStyle(fontSize: 15.sp)),
                ],
              ),
      ),
    );
  }
}
