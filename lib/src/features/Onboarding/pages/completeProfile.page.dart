import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/services/account.service.dart';
import 'package:performance_tracker/src/components/app_select.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Onboarding/components/onboarding.components.dart';

/// Shown after the first login, before the backend has a user for it: name
/// and email (prefilled from the Google account), gender, date of birth and
/// body details. Submitting registers the user, saves the physical profile
/// and recommended goals, and opens the app.
class CompleteProfilePage extends StatefulWidget {
  const CompleteProfilePage({super.key});

  @override
  State<CompleteProfilePage> createState() => _CompleteProfilePageState();
}

class _CompleteProfilePageState extends State<CompleteProfilePage> {
  final _account = locator<AccountService>();
  final _formKey = GlobalKey<FormState>();

  late final _hint = _account.profileHint;
  late final _nameController = TextEditingController(text: _hint?.name ?? '');
  late final _emailController = TextEditingController(text: _hint?.email ?? '');
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  Gender _gender = Gender.male;
  ActivityLevel _activityLevel = ActivityLevel.moderatelyActive;
  DateTime? _dateOfBirth;
  bool _submitting = false;

  /// The Google account's email is used as is.
  bool get _emailLocked => (_hint?.email ?? '').isNotEmpty;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(now.year - 110),
      lastDate: DateTime(now.year - 5, now.month, now.day),
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_dateOfBirth == null) {
      showErrorToast(ApiException(code: 'LOCAL', message: 'Pick your date of birth'));
      return;
    }

    setState(() => _submitting = true);
    try {
      // Opens the app when done (the shell follows AccountService.state).
      await _account.completeProfile(
        name: _nameController.text,
        email: _emailController.text,
        gender: _gender,
        dateOfBirth: _dateOfBirth!,
        height: double.parse(_heightController.text),
        weight: double.parse(_weightController.text),
        activityLevel: _activityLevel,
      );
    } catch (e) {
      showErrorToast(e);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Required' : null;

  String? Function(String?) _number(double min, double max, String unit) {
    return (value) {
      final parsed = double.tryParse(value?.trim() ?? '');
      if (parsed == null) return 'Enter a number';
      if (parsed < min || parsed > max) {
        return 'Between ${min.round()} and ${max.round()} $unit';
      }
      return null;
    };
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: 12.h);
    return Scaffold(
      backgroundColor: BACKGROUND,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
            children: [
              Text(
                'Complete your profile',
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.w700,
                  color: TEXT_PRIMARY,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                'We use these to work out your calorie and training targets. '
                'You can change them later on the Profile page.',
                style: TextStyle(fontSize: 13.sp, color: TEXT_SECONDARY),
              ),
              SizedBox(height: 24.h),
              const OnboardingSection('About you'),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: onboardingInputDecoration('Name'),
                validator: _required,
              ),
              gap,
              TextFormField(
                controller: _emailController,
                enabled: !_emailLocked,
                keyboardType: TextInputType.emailAddress,
                decoration: onboardingInputDecoration('Email'),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.isEmpty) return 'Required';
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
              ),
              gap,
              AppSelectFormField<Gender>(
                value: _gender,
                decoration: onboardingInputDecoration('Gender'),
                items: [
                  for (final g in Gender.values)
                    AppSelectItem(
                      value: g,
                      label: g.name[0].toUpperCase() + g.name.substring(1),
                    ),
                ],
                onChanged: (g) => setState(() => _gender = g ?? _gender),
              ),
              gap,
              InkWell(
                borderRadius: BorderRadius.circular(10.r),
                onTap: _pickDateOfBirth,
                child: InputDecorator(
                  decoration: onboardingInputDecoration('Date of birth'),
                  child: Text(
                    _dateOfBirth == null
                        ? 'Tap to pick'
                        : MaterialLocalizations.of(context)
                            .formatMediumDate(_dateOfBirth!),
                    style: TextStyle(
                      color: _dateOfBirth == null ? TEXT_SECONDARY : TEXT_PRIMARY,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 20.h),
              const OnboardingSection('Body'),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _heightController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: onboardingInputDecoration('Height', suffix: 'cm'),
                      validator: _number(
                        minimumHumanHeightInCm,
                        maximumHumanHeightInCm,
                        'cm',
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: TextFormField(
                      controller: _weightController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: onboardingInputDecoration('Weight', suffix: 'kg'),
                      validator: _number(
                        minimumHumanWeightInKg,
                        maximumHumanWeightInKg,
                        'kg',
                      ),
                    ),
                  ),
                ],
              ),
              gap,
              AppSelectFormField<ActivityLevel>(
                value: _activityLevel,
                decoration: onboardingInputDecoration('Activity level'),
                items: [
                  for (final a in ActivityLevel.values)
                    AppSelectItem(value: a, label: _activityLabel(a)),
                ],
                onChanged: (a) =>
                    setState(() => _activityLevel = a ?? _activityLevel),
              ),
              SizedBox(height: 24.h),
              OnboardingButton(
                label: 'Get started',
                busy: _submitting,
                onPressed: _submit,
              ),
              SizedBox(height: 8.h),
              TextButton(
                onPressed: _submitting ? null : _account.showSignIn,
                child: Text(
                  'Already have an account? Sign in to restore',
                  style: TextStyle(color: TEXT_SECONDARY, fontSize: 13.sp),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _activityLabel(ActivityLevel level) => switch (level) {
    ActivityLevel.sedentary => 'Sedentary',
    ActivityLevel.lightlyActive => 'Lightly active',
    ActivityLevel.moderatelyActive => 'Moderately active',
    ActivityLevel.veryActive => 'Very active',
    ActivityLevel.extraActive => 'Extra active',
  };
}
