import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/services/avatar.service.dart';
import 'package:performance_tracker/src/features/Nutrition/services/comments.service.dart';

class GreetingsWidget extends StatefulWidget {
  final Day? day;
  const GreetingsWidget({super.key, required this.day});

  @override
  State<StatefulWidget> createState() => GreetingsWidgetState();
}

class GreetingsWidgetState extends State<GreetingsWidget>
    with AutomaticKeepAliveClientMixin {
  final String greetingPlaceHolder = "Hello there 😊 \n\nWant to know how you did today?";
  bool showWholeGreetings = false;
  final avatarService = locator<AvatarService>();
  final commentService = locator<CommentsService>();
  @override
  bool get wantKeepAlive => true;

  /// Read from [CommentsService] so a generation started before the user left
  /// the page still shows here when they come back.
  bool get isGenerating =>
      widget.day != null &&
      commentService.isGenerating(CommentKind.diet, widget.day!);

  handleGreetingContainerChange()async {
    if (isGenerating) return;
    if(showWholeGreetings)
    {
      showWholeGreetings = false;
      refreshState();
      return;
    }
    await handleGetGreeting();
  }

  refreshState()
  {
    if(!mounted) return;
    setState(() {});
  }

  handleGetGreeting()async
  {
    final day = widget.day;
    if (day == null) return;
    showWholeGreetings = true;
    refreshState();
    try {
      await commentService.setDietComments(day);
    } catch (e) {
      if (mounted) showErrorToast(e);
    }
    refreshState();
  }

  /// Picks up a generation still running for this day (started before the
  /// user navigated away).
  void _resumeIfGenerating() {
    if (isGenerating) handleGetGreeting();
  }

  void _onGeneratingChanged() => refreshState();

  @override
  void initState() {
    super.initState();
    commentService.generating.addListener(_onGeneratingChanged);
    _resumeIfGenerating();
  }

  @override
  void didUpdateWidget(covariant GreetingsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day?.dayTime != widget.day?.dayTime) _resumeIfGenerating();
  }

  @override
  void dispose() {
    commentService.generating.removeListener(_onGeneratingChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return GestureDetector(
      onTap: () {
        handleGreetingContainerChange();
      },
      child: AnimatedContainer(
        key: ValueKey(widget.day!.dayTime),
        duration: Duration(milliseconds: 250), // Animation duration
        curve: Curves.decelerate,
        decoration: BoxDecoration(
          color: CONT_BACKGROUND,
          borderRadius: BorderRadius.all(Radius.circular(8.r)),
        ),
        width: double.infinity,
        constraints: showWholeGreetings
            ? BoxConstraints(minHeight: 110.h, maxHeight: 300.h)
            : BoxConstraints(minHeight: 110.h, maxHeight: 110.h),
        child:isGenerating?SizedBox(
          height: 110.h,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Hmmm lets see..'),
              SizedBox(width: 20.w,),
              SpinKitSpinningLines(color: TEXT_SECONDARY,size: 30.w,),
            ],
          ),
        ) :Padding(
          padding: EdgeInsets.all(8.0.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 80.w,
                height: 80.h,
                child: Center(
                  child: Stack(
                    children: [
                      Positioned(
                        bottom: -20.h,
                        left: 0,
                        child: Container(
                          width: 75.w,
                          height: 75.h,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: PRIMARY.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                      avatarService.getGreetingAvatar(width: 80.w, height: 80.h),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: SingleChildScrollView(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Material(
                      color: SURFACE,
                      borderRadius: BorderRadius.circular(8.r),
                      child: InkWell(
                        onTap: () {
                          handleGreetingContainerChange();
                        },
                        child: Padding(
                          padding: EdgeInsets.all(8.0.w),
                          child: showWholeGreetings? Text(
                            widget
                                    .day
                                    ?.comments
                                    ?.overallDietComments
                                    ?.comment ??
                                'Hmmmm\n\nLooks like you forgot to track your calories this day.',
                            style: TextStyle(height: 1.6),
                          ):Text(greetingPlaceHolder),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
