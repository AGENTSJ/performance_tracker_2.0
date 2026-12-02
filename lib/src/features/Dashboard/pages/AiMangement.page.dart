import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/AiKeyCard.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/ai_models_card.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/logs.view.dart';

/// Everything AI in one place: the Gemini API key, the models the agents use
/// and the AI activity logs.
class AimangementPage extends StatelessWidget {
  const AimangementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        foregroundColor: TEXT_PRIMARY,
        title: const Text('AI Management'),
        backgroundColor: BACKGROUND,
        scrolledUnderElevation: 0,
      ),
      backgroundColor: BACKGROUND,
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
            sliver: SliverMainAxisGroup(
              slivers: [
                const SliverToBoxAdapter(child: ApiKeyWidget()),
                SliverToBoxAdapter(child: SizedBox(height: 22.h)),
                SliverToBoxAdapter(
                  child: _SectionTitle(
                    'Models',
                    'Which Gemini model each agent uses',
                  ),
                ),
                const SliverToBoxAdapter(child: AiModelsCard()),
                SliverToBoxAdapter(child: SizedBox(height: 22.h)),
                const LogsSliver(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  const _SectionTitle(this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h, left: 2.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              color: TEXT_PRIMARY,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            subtitle,
            style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
          ),
        ],
      ),
    );
  }
}
