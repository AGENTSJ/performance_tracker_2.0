import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/constants.ui.dart';

/// The food's initial on a tint picked from its name, so a list of foods
/// reads at a glance. The same food gets the same tint on every screen.
class FoodAvatar extends StatelessWidget {
  final String name;

  /// Side length in logical pixels (before screen scaling).
  final double size;
  const FoodAvatar({super.key, required this.name, this.size = 44});

  static const _tints = [
    PROTEIN_COLOR,
    CARBS_COLOR,
    FAT_COLOR,
    FIBER_COLOR,
    ACCENT,
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    final tint =
        _tints[trimmed.codeUnits.fold<int>(0, (a, c) => a + c) % _tints.length];
    return Container(
      width: size.w,
      height: size.w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular((size * 0.27).r),
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: (size * 0.41).sp,
          fontWeight: FontWeight.w700,
          color: tint,
        ),
      ),
    );
  }
}
