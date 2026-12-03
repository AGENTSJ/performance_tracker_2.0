import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/services/config.service.dart';

/// The app's appearance: a light and a dark option, each with a small preview
/// of the theme. Follows [ConfigService.darkThemeNotifier], so it always shows
/// the theme in use.
class DarkModeToggle extends StatelessWidget {
  const DarkModeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final config = locator<ConfigService>();
    return ValueListenableBuilder<bool>(
      valueListenable: config.darkThemeNotifier,
      builder: (context, isDark, _) => Container(
        decoration: BoxDecoration(
          color: SURFACE2,
          borderRadius: BorderRadius.circular(8.r),
        ),
        padding: EdgeInsets.all(14.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(9.r),
                  decoration: BoxDecoration(
                    color: PRIMARY.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: PRIMARY,
                    size: 18.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appearance',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 15.sp,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Choose how the app looks',
                        style: TextStyle(
                          color: TEXT_SECONDARY,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: _ThemeOption(
                    label: 'Light',
                    icon: Icons.light_mode_rounded,
                    selected: !isDark,
                    palette: _PreviewPalette.light,
                    onTap: () => config.setDarkMode(false),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: _ThemeOption(
                    label: 'Dark',
                    icon: Icons.dark_mode_rounded,
                    selected: isDark,
                    palette: _PreviewPalette.dark,
                    onTap: () => config.setDarkMode(true),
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

/// The colours a theme preview is drawn with (fixed, so each preview shows
/// its own theme whichever one is active).
class _PreviewPalette {
  final Color background;
  final Color surface;
  final Color bar;
  final Color accent;
  const _PreviewPalette({
    required this.background,
    required this.surface,
    required this.bar,
    required this.accent,
  });

  static const light = _PreviewPalette(
    background: Color(0xFFF3F3F3),
    surface: Colors.white,
    bar: Color(0xFFD9DEE4),
    accent: Color(0xff4F83CC),
  );

  static const dark = _PreviewPalette(
    background: Color(0xFF181A1B),
    surface: Color(0xFF2C313A),
    bar: Color(0xFF454B55),
    accent: Color(0xff0476BC),
  );
}

class _ThemeOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final _PreviewPalette palette;
  final VoidCallback onTap;

  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: selected ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.all(8.r),
        decoration: BoxDecoration(
          color: SURFACE,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(
            color: selected ? PRIMARY : BORDER_PRIMARY,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          children: [
            _preview(),
            SizedBox(height: 8.h),
            Row(
              children: [
                Icon(
                  icon,
                  size: 15.sp,
                  color: selected ? PRIMARY : TEXT_SECONDARY,
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: selected ? PRIMARY : TEXT_SECONDARY,
                    ),
                  ),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: selected ? 1 : 0,
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 16.sp,
                    color: PRIMARY,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A tiny mock screen in [palette]: a header bar and two cards.
  Widget _preview() {
    Widget bar(double widthFactor, Color color, double height) =>
        FractionallySizedBox(
          widthFactor: widthFactor,
          alignment: Alignment.centerLeft,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3.r),
            ),
          ),
        );

    Widget card(double widthFactor) => Container(
      padding: EdgeInsets.all(6.r),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        children: [
          Container(
            width: 12.r,
            height: 12.r,
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.8),
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 6.w),
          Expanded(child: bar(widthFactor, palette.bar, 5.h)),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(6.r),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(7.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(0.45, palette.accent, 6.h),
          SizedBox(height: 6.h),
          card(0.8),
          SizedBox(height: 4.h),
          card(0.55),
        ],
      ),
    );
  }
}
