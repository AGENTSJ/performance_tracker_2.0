import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/services/ai.service.dart';
import 'package:performance_tracker/src/components/model_picker.dialog.dart';

/// Picks the Gemini models the app's agents use, in one place. The coach
/// drawer and the AI food creator show (and can change) the same settings.
class AiModelsCard extends StatelessWidget {
  const AiModelsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ai = locator<AiService>();
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      child: Column(
        children: [
          _ModelRow(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Chat model',
            description: 'Coach chat, AI food creator and reports',
            notifier: ai.selectedModelNotifier,
            onPicked: ai.setSelectedModel,
          ),
          Divider(height: 1, thickness: 1, color: BORDER_SECONDARY),
          _ModelRow(
            icon: FontAwesomeIcons.gears,
            title: 'Act model',
            description: 'Used when the coach applies advice to your plan',
            notifier: ai.selectedActModelNotifier,
            onPicked: ai.setSelectedActModel,
          ),
        ],
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final ValueNotifier<String> notifier;
  final Future<void> Function(String model) onPicked;

  const _ModelRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.notifier,
    required this.onPicked,
  });

  Future<void> _pick(BuildContext context) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => ModelPickerDialog(currentModel: notifier.value),
    );
    if (selected != null) await onPicked(selected);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _pick(context),
        borderRadius: BorderRadius.circular(14.r),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          child: Row(
            children: [
              Container(
                width: 36.r,
                height: 36.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PRIMARY.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, size: 16.sp, color: PRIMARY),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: TEXT_PRIMARY,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      description,
                      style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
                    ),
                    SizedBox(height: 6.h),
                    ValueListenableBuilder<String>(
                      valueListenable: notifier,
                      builder: (context, model, _) => Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 3.h,
                        ),
                        decoration: BoxDecoration(
                          color: SURFACE,
                          borderRadius: BorderRadius.circular(6.r),
                          border: Border.all(color: BORDER_PRIMARY),
                        ),
                        child: Text(
                          AiService.modelLabel(model),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            color: PRIMARY,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Icon(
                Icons.chevron_right_rounded,
                color: TEXT_SECONDARY,
                size: 22.sp,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
