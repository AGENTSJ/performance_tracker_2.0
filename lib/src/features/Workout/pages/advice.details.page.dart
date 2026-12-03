import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/src/components/app_select.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Workout/models/advice.model.dart';
import 'package:performance_tracker/src/features/Workout/services/advice.service.dart';

class AdviceDetailsPage extends StatefulWidget {
  final Advice? advice;
  final AdviceSet adviceSetF;
  final bool readonly;
  final Function() onUpdate;
  const AdviceDetailsPage({
    super.key,
    required this.advice,
    required this.adviceSetF,
    required this.readonly,
    required this.onUpdate,
  });

  @override
  State<AdviceDetailsPage> createState() => _AdviceDetailsPageState();
}

class _AdviceDetailsPageState extends State<AdviceDetailsPage> {
  final AdviceService adviceService = locator<AdviceService>();
  late final TextEditingController titleController;
  late final TextEditingController statementController;
  late final TextEditingController conditionController;
  late AdviceSet adviceSet;
  bool _saving = false;

  static const _statusTitles = {
    AdviceStatus.onGoing: 'On Going',
    AdviceStatus.worked: 'Worked',
    AdviceStatus.notWorked: 'Not Worked',
  };

  @override
  void initState() {
    super.initState();
    adviceSet = widget.adviceSetF;
    titleController = TextEditingController(text: widget.advice?.title);
    statementController = TextEditingController(
      text: widget.advice?.adviceDesc,
    );
    conditionController = TextEditingController(
      text: widget.advice?.conditions,
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    statementController.dispose();
    conditionController.dispose();
    super.dispose();
  }

  void _handleSubmit() async {
    if (_saving) return;
    final title = titleController.text.trim();
    final statement = statementController.text.trim();
    final condition = conditionController.text.trim();

    if (title.isEmpty || statement.isEmpty || condition.isEmpty) {
      showErrorToast('Fill in the title, advice and conditions');
      return;
    }
    _saving = true;
    try {
      adviceSet.advices.add(
        Advice(
          title: title,
          adviceDesc: statement,
          conditions: condition,
          date: DateTime.now(),
        ),
      );
      await adviceService.updateAdvice(adviceSet.key, adviceSet);
    } catch (e) {
      showErrorToast(e);
      return;
    } finally {
      _saving = false;
    }
    if (!mounted) return;
    widget.onUpdate();
    Navigator.of(context).pop();
  }

  /// In add mode the status only picks the group the new advice goes into;
  /// an existing advice is moved to that group right away.
  handleStatusChange(AdviceStatus value) async {
    if (value == adviceSet.type) return;
    final valAdviceSet = await adviceService.getAdviceByStatus(value);
    final advice = widget.advice;
    if (advice != null) {
      adviceSet.advices.remove(advice);
      valAdviceSet.advices.add(advice);
      await adviceService.updateAdvice(adviceSet.key, adviceSet);
      await adviceService.updateAdvice(valAdviceSet.key, valAdviceSet);
      widget.onUpdate();
    }
    adviceSet = valAdviceSet;
    refreshState();
  }

  refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final readonly = widget.readonly;

    return Scaffold(
      appBar: AppBar(
        foregroundColor: TEXT_PRIMARY,
        title: Text(readonly ? 'View Advice' : 'Add Advice'),
        backgroundColor: BACKGROUND,
        actions: [
          if (!readonly)
            IconButton(icon: Icon(Icons.check), onPressed: _handleSubmit),
        ],
      ),
      backgroundColor: BACKGROUND,
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: SURFACE2,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: SURFACE2,
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border(
                          bottom: BorderSide(color: BORDER_SECONDARY),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(14.h),
                        child: Row(
                          children: [
                            Text(
                              "Title",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 16.sp,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(10.w),
                      child: TextField(
                        controller: titleController,
                        maxLines: null,
                        readOnly: readonly,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: SURFACE,
                          border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: SURFACE2,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: SURFACE2,
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border(
                          bottom: BorderSide(color: BORDER_SECONDARY),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(14.h),
                        child: Row(
                          children: [
                            Text(
                              "Advice",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 16.sp,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(10.w),
                      child: TextField(
                        controller: statementController,
                        maxLines: null,
                        readOnly: readonly,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: SURFACE,
                          border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: SURFACE2,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: SURFACE2,
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border(
                          bottom: BorderSide(color: BORDER_SECONDARY),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(14.h),
                        child: Row(
                          children: [
                            Text(
                              "Conditions",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 16.sp,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(10.w),
                      child: TextField(
                        controller: conditionController,
                        maxLines: null,
                        readOnly: readonly,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: SURFACE,
                          border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(color: SURFACE2,borderRadius: BorderRadius.circular(8.r)),
                child: Padding(
                  padding: EdgeInsets.all(14.0.r),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          "Select Status:",
                          style: TextStyle(fontWeight: FontWeight.w500,fontSize: 14.sp),

                        ),
                      ),
                      Expanded(
                        child: AppSelect<AdviceStatus>(
                          compact: true,
                          hint: 'Choose',
                          value: adviceSet.type,
                          items: [
                            for (final status in AdviceStatus.values)
                              AppSelectItem(
                                value: status,
                                label: _statusTitles[status] ?? status.name,
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) handleStatusChange(value);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!readonly) SizedBox(height: 20),
              if (!readonly)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _handleSubmit,
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: PRIMARY,
                          side: BorderSide(color: BORDER_PRIMARY, width: 1),
                          padding: EdgeInsets.all(12.r),
                          foregroundColor: TEXT_PRIMARY,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadiusGeometry.circular(4.r),
                          ),
                        ),
                        child: Text('Add'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
