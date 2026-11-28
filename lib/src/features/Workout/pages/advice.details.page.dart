import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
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
  late AdviceStatus _status;
  late AdviceCategory _category;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.advice?.status ?? widget.adviceSetF.type;
    _category = widget.advice?.category ?? AdviceCategory.training;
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
      showErrorToast(
        ApiException(
          code: 'LOCAL',
          message: 'Fill in the title, advice and conditions',
        ),
      );
      return;
    }
    _saving = true;
    final created = await runWithLoader(
      context,
      () => adviceService.createAdvice(
        Advice(
          title: title,
          adviceDesc: statement,
          conditions: condition,
          date: DateTime.now(),
          category: _category,
          status: _status,
        ),
      ),
    );
    _saving = false;
    if (created == null || !mounted) return;
    widget.onUpdate();
    Navigator.of(context).pop();
  }

  /// In add mode the status is just picked; for an existing advice it is
  /// saved right away.
  handleStatusChange(AdviceStatus value) async {
    final advice = widget.advice;
    if (advice == null) {
      setState(() => _status = value);
      return;
    }
    if (value == _status) return;
    final saved = await runWithLoader(
      context,
      () => adviceService.updateAdviceStatus(advice, value),
    );
    if (saved == null) return;
    _status = saved.status;
    widget.onUpdate();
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
                          "Category:",
                          style: TextStyle(fontWeight: FontWeight.w500,fontSize: 14.sp),
                        ),
                      ),
                      Expanded(
                        child: readonly
                            ? Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  _category.displayName,
                                  style: TextStyle(color: TEXT_PRIMARY),
                                ),
                              )
                            : DropdownButtonHideUnderline(
                                child: DropdownButton2<AdviceCategory>(
                                  isExpanded: true,
                                  value: _category,
                                  items: AdviceCategory.values.map((category) {
                                    return DropdownMenuItem<AdviceCategory>(
                                      value: category,
                                      child: Text(
                                        category.displayName,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: TEXT_PRIMARY),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    if (value != null) {
                                      setState(() => _category = value);
                                    }
                                  },
                                  buttonStyleData: const ButtonStyleData(
                                    padding: EdgeInsets.symmetric(horizontal: 12),
                                    height: 40,
                                  ),
                                  menuItemStyleData: const MenuItemStyleData(height: 40),
                                ),
                              ),
                      ),
                    ],
                  ),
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
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton2<AdviceStatus>(
                            isExpanded: true,
                            hint: Text("Choose",style: TextStyle(color: TEXT_PRIMARY),),
                            value: _status,
                            items: AdviceStatus.values.map((status) {
                              return DropdownMenuItem<AdviceStatus>(
                                value: status,
                                child: Text(AdviceService.titles[status] ?? status.name,style: TextStyle(color: TEXT_PRIMARY),),
                              );
                            }).toList(),
                            onChanged: (value) {
                              handleStatusChange(value!);
                            },
                            buttonStyleData: const ButtonStyleData(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              height: 40,
                            ),
                            menuItemStyleData: const MenuItemStyleData(height: 40),
                          ),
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
