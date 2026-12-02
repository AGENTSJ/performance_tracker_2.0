import 'dart:math' as math;

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/constants.ui.dart';

/// One option of an [AppSelect] or [AppSelectFormField].
class AppSelectItem<T> {
  final T value;
  final String label;

  /// Smaller second line, shown in the open menu only.
  final String? subtitle;

  /// Shown before the label, in the menu and in the closed select.
  final Widget? leading;

  const AppSelectItem({
    required this.value,
    required this.label,
    this.subtitle,
    this.leading,
  });
}

/// The app's select: a field-like button that opens a rounded menu below it,
/// with the current option highlighted and ticked.
///
/// Like [DropdownButton], exactly one item may have [value] (or [value] is
/// null and the [hint] shows). Passing a null [onChanged] disables it and
/// shows [disabledHint] when there is no value.
class AppSelect<T> extends StatefulWidget {
  final T? value;
  final List<AppSelectItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;
  final String? disabledHint;

  /// A shorter button, for selects inside headers and dense rows.
  final bool compact;
  final double? menuMaxHeight;

  const AppSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
    this.disabledHint,
    this.compact = false,
    this.menuMaxHeight,
  });

  @override
  State<AppSelect<T>> createState() => _AppSelectState<T>();
}

class _AppSelectState<T> extends State<AppSelect<T>> {
  bool _open = false;

  bool get _enabled => widget.onChanged != null && widget.items.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    // Taller with large system font sizes, so the label never overflows.
    final height = math.max(
      widget.compact ? 38.h : 46.h,
      _lineHeight(context, 14.sp) + 14,
    );
    final itemHeight = _itemHeightFor(context, widget.items);
    return DropdownButtonHideUnderline(
      child: DropdownButton2<T>(
        isExpanded: true,
        value: widget.value,
        items: _menuItems(widget.items, widget.value, itemHeight),
        selectedItemBuilder: (context) => _selectedItems(widget.items),
        hint: widget.hint == null ? null : _hintText(widget.hint!),
        disabledHint: widget.disabledHint == null
            ? null
            : _hintText(widget.disabledHint!),
        onChanged: widget.onChanged,
        onMenuStateChange: (open) => setState(() => _open = open),
        buttonStyleData: ButtonStyleData(
          height: height,
          padding: EdgeInsets.only(left: 12.w, right: 8.w),
          decoration: BoxDecoration(
            color: _enabled ? SURFACE : SURFACE.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: _open ? PRIMARY : BORDER_PRIMARY,
              width: _open ? 1.4 : 1,
            ),
          ),
        ),
        iconStyleData: _iconStyle(),
        dropdownStyleData: _dropdownStyle(widget.menuMaxHeight),
        menuItemStyleData: _menuItemStyle(itemHeight),
      ),
    );
  }
}

/// [AppSelect] as a [FormField] inside an [InputDecorator], for forms: the
/// [decoration] draws the border and label. [value] is the initial value; give
/// the field a new key to reset it.
class AppSelectFormField<T> extends StatelessWidget {
  final T? value;
  final List<AppSelectItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final InputDecoration decoration;
  final String? hint;
  final FormFieldValidator<T>? validator;

  const AppSelectFormField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.decoration,
    this.hint,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final itemHeight = _itemHeightFor(context, items);
    return DropdownButtonFormField2<T>(
      isExpanded: true,
      value: value,
      items: _menuItems(items, value, itemHeight),
      selectedItemBuilder: (context) => _selectedItems(items),
      hint: hint == null ? null : _hintText(hint!),
      onChanged: onChanged,
      validator: validator,
      decoration: decoration,
      // The decorator's content padding spaces the field, as it does for
      // Material's DropdownButtonFormField.
      buttonStyleData: const ButtonStyleData(padding: EdgeInsets.zero),
      iconStyleData: _iconStyle(),
      dropdownStyleData: _dropdownStyle(null),
      menuItemStyleData: _menuItemStyle(itemHeight),
    );
  }
}

/// The height a line of [fontSize] text takes with the system font scale.
double _lineHeight(BuildContext context, double fontSize) =>
    MediaQuery.textScalerOf(context).scale(fontSize) * 1.45;

/// Menu row height: 44 (scaled), or more when the text needs it.
double _itemHeightFor<T>(BuildContext context, List<AppSelectItem<T>> items) {
  final hasSubtitle = items.any((item) => item.subtitle != null);
  final content =
      _lineHeight(context, 14.sp) +
      (hasSubtitle ? _lineHeight(context, 11.sp) : 0) +
      // The highlight's inset plus a little breathing room.
      12;
  return math.max(44.h, content);
}

Widget _hintText(String text) => Text(
  text,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(fontSize: 14.sp, color: TEXT_TERTIARY),
);

/// Menu rows: the selected one is tinted, bold and ticked.
List<DropdownMenuItem<T>> _menuItems<T>(
  List<AppSelectItem<T>> items,
  T? value,
  double height,
) {
  return [
    for (final item in items)
      DropdownMenuItem<T>(
        value: item.value,
        child: _MenuRow(item: item, selected: item.value == value, height: height),
      ),
  ];
}

/// What the closed select shows for each item: its leading and label.
List<Widget> _selectedItems<T>(List<AppSelectItem<T>> items) {
  return [
    for (final item in items)
      Row(
        children: [
          if (item.leading != null) ...[item.leading!, SizedBox(width: 8.w)],
          Expanded(
            child: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: TEXT_PRIMARY,
              ),
            ),
          ),
        ],
      ),
  ];
}

IconStyleData _iconStyle() => IconStyleData(
  icon: const Icon(Icons.keyboard_arrow_down_rounded),
  openMenuIcon: Icon(Icons.keyboard_arrow_up_rounded, color: PRIMARY),
  iconSize: 22.sp,
  iconEnabledColor: TEXT_SECONDARY,
  iconDisabledColor: TEXT_TERTIARY,
);

DropdownStyleData _dropdownStyle(double? maxHeight) => DropdownStyleData(
  maxHeight: maxHeight ?? 300.h,
  // A small gap between the button and the menu.
  offset: Offset(0, -6.h),
  padding: EdgeInsets.symmetric(vertical: 6.h),
  decoration: BoxDecoration(
    color: SURFACE2,
    borderRadius: BorderRadius.circular(12.r),
    border: Border.all(color: BORDER_PRIMARY),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.12),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ],
  ),
  scrollbarTheme: ScrollbarThemeData(
    radius: Radius.circular(8.r),
    thickness: const WidgetStatePropertyAll(4),
    thumbVisibility: const WidgetStatePropertyAll(true),
  ),
);

MenuItemStyleData _menuItemStyle(double height) => MenuItemStyleData(
  height: height,
  padding: EdgeInsets.symmetric(horizontal: 6.w),
  overlayColor: WidgetStatePropertyAll(PRIMARY.withValues(alpha: 0.06)),
);

class _MenuRow<T> extends StatelessWidget {
  final AppSelectItem<T> item;
  final bool selected;
  final double height;

  const _MenuRow({
    required this.item,
    required this.selected,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      // The menu item centers its child, so size the highlight explicitly.
      height: height - 4.h,
      padding: EdgeInsets.symmetric(horizontal: 10.w),
      decoration: BoxDecoration(
        color: selected ? PRIMARY.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        children: [
          if (item.leading != null) ...[item.leading!, SizedBox(width: 10.w)],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? PRIMARY : TEXT_PRIMARY,
                  ),
                ),
                if (item.subtitle != null)
                  Text(
                    item.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
                  ),
              ],
            ),
          ),
          if (selected) ...[
            SizedBox(width: 8.w),
            Icon(Icons.check_rounded, size: 18.sp, color: PRIMARY),
          ],
        ],
      ),
    );
  }
}
