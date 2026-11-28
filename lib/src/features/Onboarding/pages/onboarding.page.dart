import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/services/account.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';

/// First screen when nobody is signed in: pick the server, then create an
/// account or sign in with an existing user id.
///
/// Signing in flips the auth service's `signedIn`, and the app shell then
/// shows the main app; this page doesn't navigate itself.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

enum _Mode { register, signIn }

class _OnboardingPageState extends State<OnboardingPage> {
  final _api = locator<ApiClient>();
  final _account = locator<AccountService>();
  final _formKey = GlobalKey<FormState>();

  late final _serverController = TextEditingController(text: _api.baseUrl);
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _userIdController = TextEditingController();

  _Mode _mode = _Mode.register;
  Gender _gender = Gender.male;
  ActivityLevel _activityLevel = ActivityLevel.moderatelyActive;
  DateTime? _dateOfBirth;

  bool _submitting = false;
  bool _checkingServer = false;
  bool? _serverReachable;

  @override
  void dispose() {
    _serverController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _userIdController.dispose();
    super.dispose();
  }

  Future<void> _checkServer() async {
    setState(() {
      _checkingServer = true;
      _serverReachable = null;
    });
    await _api.setBaseUrl(_serverController.text);
    final reachable = await _api.ping();
    if (!mounted) return;
    setState(() {
      _checkingServer = false;
      _serverReachable = reachable;
    });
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
    if (_mode == _Mode.register && _dateOfBirth == null) {
      showErrorToast(
        ApiException(code: 'LOCAL', message: 'Pick your date of birth'),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await _api.setBaseUrl(_serverController.text);
      if (_mode == _Mode.register) {
        await _account.register(
          name: _nameController.text,
          email: _emailController.text,
          gender: _gender,
          dateOfBirth: _dateOfBirth!,
          height: double.parse(_heightController.text),
          weight: double.parse(_weightController.text),
          activityLevel: _activityLevel,
        );
      } else {
        await _account.signInWithUserId(int.parse(_userIdController.text));
      }
    } catch (e) {
      if (e is ApiException && e.isUnauthorized) {
        showErrorToast(
          ApiException(code: 'LOCAL', message: 'No user with that id'),
        );
      } else {
        showErrorToast(e);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  InputDecoration _decoration(String label, {String? suffix, String? hint}) {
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
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: PRIMARY, width: 1.5),
      ),
    );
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
    return Scaffold(
      backgroundColor: BACKGROUND,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
            children: [
              Image.asset('assets/logo3.1.png', height: 72.h),
              SizedBox(height: 16.h),
              Text(
                'Welcome',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w700,
                  color: TEXT_PRIMARY,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                'Your nutrition and training data is stored in the cloud. '
                'Your journal and AI coach stay on this device.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.sp, color: TEXT_SECONDARY),
              ),
              SizedBox(height: 24.h),
              _section('Server'),
              TextFormField(
                controller: _serverController,
                keyboardType: TextInputType.url,
                decoration: _decoration(
                  'Server URL',
                  hint: 'http://10.0.2.2:8080',
                ),
                validator: (v) {
                  final uri = Uri.tryParse(v?.trim() ?? '');
                  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
                    return 'Enter a URL like http://192.168.1.10:8080';
                  }
                  return null;
                },
                onChanged: (_) => setState(() => _serverReachable = null),
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _checkingServer ? null : _checkServer,
                    icon: _checkingServer
                        ? SizedBox(
                            width: 16.w,
                            height: 16.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: PRIMARY,
                            ),
                          )
                        : Icon(Icons.wifi_tethering, color: PRIMARY),
                    label: Text(
                      'Test connection',
                      style: TextStyle(color: PRIMARY),
                    ),
                  ),
                  if (_serverReachable != null)
                    Row(
                      children: [
                        Icon(
                          _serverReachable! ? Icons.check_circle : Icons.cancel,
                          color: _serverReachable! ? SUCCESS : ACCENT,
                          size: 18.sp,
                        ),
                        SizedBox(width: 4.w),
                        Text(
                          _serverReachable! ? 'Connected' : 'Not reachable',
                          style: TextStyle(
                            color: TEXT_SECONDARY,
                            fontSize: 12.sp,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              SizedBox(height: 16.h),
              SegmentedButton<_Mode>(
                segments: const [
                  ButtonSegment(
                    value: _Mode.register,
                    label: Text('Create account'),
                  ),
                  ButtonSegment(
                    value: _Mode.signIn,
                    label: Text('I have a user ID'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: _submitting
                    ? null
                    : (s) => setState(() => _mode = s.first),
              ),
              SizedBox(height: 20.h),
              if (_mode == _Mode.register) ..._registerFields(),
              if (_mode == _Mode.signIn) ..._signInFields(),
              SizedBox(height: 24.h),
              SizedBox(
                height: 48.h,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PRIMARY,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? SpinKitThreeBounce(color: Colors.white, size: 18.sp)
                      : Text(
                          _mode == _Mode.register ? 'Get started' : 'Sign in',
                          style: TextStyle(fontSize: 15.sp),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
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

  List<Widget> _registerFields() {
    final gap = SizedBox(height: 12.h);
    return [
      _section('About you'),
      TextFormField(
        controller: _nameController,
        textCapitalization: TextCapitalization.words,
        decoration: _decoration('Name'),
        validator: _required,
      ),
      gap,
      TextFormField(
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        decoration: _decoration('Email'),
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
      DropdownButtonFormField<Gender>(
        value: _gender,
        decoration: _decoration('Gender'),
        items: [
          for (final g in Gender.values)
            DropdownMenuItem(
              value: g,
              child: Text(g.name[0].toUpperCase() + g.name.substring(1)),
            ),
        ],
        onChanged: (g) => setState(() => _gender = g ?? _gender),
      ),
      gap,
      InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: _pickDateOfBirth,
        child: InputDecorator(
          decoration: _decoration('Date of birth'),
          child: Text(
            _dateOfBirth == null
                ? 'Tap to pick'
                : MaterialLocalizations.of(context).formatMediumDate(_dateOfBirth!),
            style: TextStyle(
              color: _dateOfBirth == null ? TEXT_SECONDARY : TEXT_PRIMARY,
            ),
          ),
        ),
      ),
      SizedBox(height: 20.h),
      _section('Body'),
      Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: _heightController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: _decoration('Height', suffix: 'cm'),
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
              decoration: _decoration('Weight', suffix: 'kg'),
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
      DropdownButtonFormField<ActivityLevel>(
        value: _activityLevel,
        decoration: _decoration('Activity level'),
        items: [
          for (final a in ActivityLevel.values)
            DropdownMenuItem(value: a, child: Text(_activityLabel(a))),
        ],
        onChanged: (a) => setState(() => _activityLevel = a ?? _activityLevel),
      ),
    ];
  }

  List<Widget> _signInFields() => [
    _section('Existing account'),
    TextFormField(
      controller: _userIdController,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: _decoration('User ID'),
      validator: (v) =>
          (int.tryParse(v?.trim() ?? '') ?? 0) > 0 ? null : 'Enter your user ID',
    ),
    SizedBox(height: 8.h),
    Text(
      'Your user ID is shown on the Profile page. This temporary sign-in will '
      'be replaced by a proper login.',
      style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
    ),
  ];

  static String _activityLabel(ActivityLevel level) => switch (level) {
    ActivityLevel.sedentary => 'Sedentary',
    ActivityLevel.lightlyActive => 'Lightly active',
    ActivityLevel.moderatelyActive => 'Moderately active',
    ActivityLevel.veryActive => 'Very active',
    ActivityLevel.extraActive => 'Extra active',
  };
}
