import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/core/services/account.service.dart';
import 'package:performance_tracker/core/services/dataAdaptation.service.dart';
import 'package:performance_tracker/core/services/avatar.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/goals.widget.dart';
import 'package:file_picker/file_picker.dart';
import 'package:performance_tracker/src/features/Dashboard/pages/AiMangement.page.dart';
import 'package:performance_tracker/src/features/Dashboard/pages/journeyManagement.page.dart';
import 'package:performance_tracker/src/features/Nutrition/pages/foodManagement.page.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/darkModeToggle.dart';

class ProfilePageModule extends StatefulWidget {
  const ProfilePageModule({super.key});
  @override
  State<ProfilePageModule> createState() => _ProfilePageModuleState();
}

class _ProfilePageModuleState extends State<ProfilePageModule> {
  final _formKey = GlobalKey<FormState>();
  final userService = locator<UserService>();
  final avatarService = locator<AvatarService>();
  final dataservice = locator<DataService>();
  final accountService = locator<AccountService>();
  final apiClient = locator<ApiClient>();
  final nameController = TextEditingController();
  final heightController = TextEditingController();
  final weightController = TextEditingController();
  Gender _selectedGender = Gender.other;
  ActivityLevel _selectedActivity = ActivityLevel.sedentary;
  DateTime? _dateOfBirth;
  bool isUserFormUpdated = false;
  bool ignoreChanges = false;
  User? user;
  bool isLoaded = false;
  Object? loadError;
  bool isExporting = false;

  /// Bumped after a profile save so the goals card recomputes with the new
  /// body.
  int _goalsKey = 0;

  /// Bumped when the form is refilled, so the dropdowns pick up the values.
  int _formVersion = 0;

  @override
  void initState() {
    super.initState();
    setUpProfilePageUi();
  }

  Future<void> setUpProfilePageUi({bool refresh = false}) async {
    try {
      user = await userService.getUserData(refresh: refresh);
      _fillForm(user!);
      loadError = null;
    } catch (e) {
      if (!isLoaded) {
        loadError = e;
      } else {
        showErrorToast(e);
      }
    }
    if (!isLoaded) {
      await Future.delayed(Duration(milliseconds: WAITING_PERIOD_PAGE_SWITCH_MS));
    }
    isLoaded = true;
    if (mounted) setState(() {});
  }

  void _fillForm(User user) {
    ignoreChanges = true;
    nameController.text = user.name;
    heightController.text = user.height.toString();
    weightController.text = user.weight.toString();
    _selectedGender = user.gender;
    _selectedActivity = user.activityLevel ?? ActivityLevel.sedentary;
    _dateOfBirth = user.dateOfBirth;
    _formVersion++;
    ignoreChanges = false;
    isUserFormUpdated = false;
  }

  void _markChanged() {
    if (ignoreChanges) return;
    setState(() => isUserFormUpdated = true);
  }

  /// Saves a copy of the user with the form's values; the cached user only
  /// changes once the server has accepted it.
  Future<void> _saveUserData() async {
    final current = user!;
    final edited = User(
      id: current.id,
      name: nameController.text.trim().isEmpty
          ? current.name
          : nameController.text.trim(),
      email: current.email,
      gender: _selectedGender,
      dateOfBirth: _dateOfBirth ?? current.dateOfBirth,
      createdAt: current.createdAt,
      height: double.tryParse(heightController.text) ?? current.height,
      weight: double.tryParse(weightController.text) ?? current.weight,
      activityLevel: _selectedActivity,
    );
    final saved = await runWithLoader(
      context,
      () => userService.updateUser(edited),
      message: 'Saving profile',
    );
    if (saved == null || !mounted) return;
    user = saved;
    _fillForm(saved);
    _goalsKey++;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated successfully!')),
    );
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
    if (picked == null || picked == _dateOfBirth) return;
    _dateOfBirth = picked;
    _markChanged();
  }

  InputDecoration getInputDecoration(String label) {
    return InputDecoration(
      labelStyle: TextStyle(color: TEXT_PRIMARY),
      labelText: label,
      filled: true,
      fillColor: CONT_BACKGROUND,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: PRIMARY, width: 0.5.w),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: PRIMARY, width: 0.5.w),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: PRIMARY, width: 1.w),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: Colors.red, width: 0.5.w),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8.r),
        borderSide: BorderSide(color: Colors.red, width: 1.w),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    heightController.dispose();
    weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BACKGROUND,
      appBar: AppBar(
        foregroundColor: TEXT_PRIMARY,
        title: const Text('Profile'),
        backgroundColor: BACKGROUND,
        scrolledUnderElevation: 0,
      ),
      body: !isLoaded
          ? LoadingPage()
          : loadError != null
          ? ErrorRetryView(
              error: loadError!,
              onRetry: () {
                setState(() {
                  isLoaded = false;
                  loadError = null;
                });
                setUpProfilePageUi(refresh: true);
              },
            )
          : RefreshIndicator(
              onRefresh: () => setUpProfilePageUi(refresh: true),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: EdgeInsets.all(16.0.w),
                  child: Column(
                    children: [
                      _profileForm(),
                      SizedBox(height: 20.h),
                      if (user != null)
                        GoalsWidget(key: ValueKey(_goalsKey), user: user!),
                      SizedBox(height: 20.h),
                      _accountCard(),
                      SizedBox(height: 20.h),
                      _backupCard(),
                      SizedBox(height: 20.h),
                      _manageCard(
                        "Ai Management",
                        "Manage",
                        () => AimangementPage(),
                      ),
                      SizedBox(height: 20.h),
                      _manageCard(
                        "Food Management",
                        "Manage foods",
                        () => FoodManagementPage(),
                      ),
                      SizedBox(height: 20.h),
                      _manageCard(
                        "Journey Management",
                        "Manage journeys",
                        () => JourneyManagementPage(),
                      ),
                      SizedBox(height: 20.h),
                      DarkModeToggle(),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _profileForm() {
    return Form(
      onChanged: _markChanged,
      key: _formKey,
      child: Container(
        decoration: BoxDecoration(
          color: CONT_BACKGROUND,
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 15.h, horizontal: 16.w),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                height: 100.h,
                child: Center(
                  child: Stack(
                    children: [
                      Positioned(
                        top: 27.h,
                        left: 4.5.w,
                        child: Container(
                          width: 90.w,
                          height: 90.h,
                          decoration: BoxDecoration(
                            color: PRIMARY,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      if (user?.gender == Gender.female) ...[
                        avatarService.getGreetingAvatar(
                          width: 100.w,
                          height: 100.h,
                        ),
                      ] else ...[
                        avatarService.getMaleAvatar(
                          width: 100.w,
                          height: 100.h,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20.h),
              TextFormField(
                decoration: getInputDecoration("Name"),
                controller: nameController,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              Padding(
                padding: EdgeInsets.only(top: 16.h, bottom: 16.h),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8.r),
                        onTap: _pickDateOfBirth,
                        child: InputDecorator(
                          decoration: getInputDecoration(
                            _dateOfBirth == null
                                ? "Date of birth"
                                : "Born (age ${_ageFrom(_dateOfBirth!)})",
                          ),
                          child: Text(
                            _dateOfBirth == null
                                ? 'Pick'
                                : MaterialLocalizations.of(
                                    context,
                                  ).formatShortDate(_dateOfBirth!),
                            style: TextStyle(color: TEXT_PRIMARY),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: DropdownButtonFormField<Gender>(
                        key: ValueKey('gender-$_formVersion'),
                        value: _selectedGender,
                        decoration: getInputDecoration("Gender"),
                        items: Gender.values.map((gender) {
                          return DropdownMenuItem(
                            value: gender,
                            child: Text(
                              gender.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w400,
                                color: TEXT_PRIMARY,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (genderVal) {
                          if (genderVal != null) _selectedGender = genderVal;
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: 16.h),
                child: Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        validator: (value) {
                          return validateHeight(value);
                        },
                        decoration: getInputDecoration("Height (Cm)"),
                        controller: heightController,
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: TextFormField(
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        validator: (value) {
                          return validateWeight(value);
                        },
                        decoration: getInputDecoration("Weight (Kg)"),
                        controller: weightController,
                      ),
                    ),
                  ],
                ),
              ),
              DropdownButtonFormField<ActivityLevel>(
                key: ValueKey('activity-$_formVersion'),
                value: _selectedActivity,
                decoration: getInputDecoration("Activity level"),
                items: ActivityLevel.values
                    .map(
                      (level) => DropdownMenuItem(
                        value: level,
                        child: Text(
                          _activityLabel(level),
                          style: TextStyle(
                            fontWeight: FontWeight.w400,
                            color: TEXT_PRIMARY,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (level) {
                  if (level != null) _selectedActivity = level;
                },
              ),
              if (isUserFormUpdated) ...[
                SizedBox(height: 16.h),
                ElevatedButton(
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      _saveUserData();
                    } else {
                      showErrorToast(
                        ApiException(code: 'LOCAL', message: 'Error in values'),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SURFACE,
                    elevation: 0,
                    minimumSize: Size(double.infinity, 40.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                  ),
                  child: Text('Save'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardTitle(String title) => Row(
    children: [
      Text(
        title,
        style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15.sp),
      ),
    ],
  );

  /// Who is signed in, which server, and sign out.
  Widget _accountCard() {
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Padding(
        padding: EdgeInsets.all(14.0.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle("Account"),
            SizedBox(height: 12.h),
            _infoRow(
              "User ID",
              "${user?.id ?? '-'}",
              trailing: IconButton(
                tooltip: 'Copy',
                icon: Icon(Icons.copy_rounded, size: 18.sp, color: TEXT_SECONDARY),
                onPressed: user == null
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: '${user!.id}'));
                        showSuccessToast('User ID copied');
                      },
              ),
            ),
            _infoRow("Email", user?.email ?? '-'),
            _infoRow(
              "Server",
              apiClient.baseUrl,
              trailing: IconButton(
                tooltip: 'Change server',
                icon: Icon(Icons.edit_rounded, size: 18.sp, color: TEXT_SECONDARY),
                onPressed: _handleChangeServer,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              "Use your user ID to sign in on another device. Your journal and "
              "AI coach data stay on this device.",
              style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
            ),
            SizedBox(height: 12.h),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent, width: 0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                ),
                onPressed: _handleSignOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text("Sign out"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {Widget? trailing}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        children: [
          SizedBox(
            width: 70.w,
            child: Text(
              label,
              style: TextStyle(color: TEXT_SECONDARY, fontSize: 13.sp),
            ),
          ),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: TEXT_PRIMARY,
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (trailing != null) trailing else SizedBox(height: 40.h),
        ],
      ),
    );
  }

  Widget _backupCard() {
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Padding(
        padding: EdgeInsets.all(14.0.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 8.h),
            _cardTitle("Backup"),
            SizedBox(height: 6.h),
            Text(
              "Backs up what stays on this device: your journal, AI coach "
              "chats and reports. Nutrition and training data is already in "
              "the cloud.",
              style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
            ),
            SizedBox(height: 14.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  style: ElevatedButton.styleFrom(backgroundColor: SURFACE),
                  onPressed: () {
                    handleUpload();
                  },
                  child: Row(
                    children: [
                      Icon(FontAwesomeIcons.download),
                      SizedBox(width: 10.w),
                      Text('Import'),
                    ],
                  ),
                ),
                SizedBox(width: 10.w),
                TextButton(
                  onPressed: () {
                    handleExport();
                  },
                  child: Row(
                    children: [
                      Icon(FontAwesomeIcons.upload),
                      SizedBox(width: 10.w),
                      Text('Export'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _manageCard(String title, String button, Widget Function() page) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8.r),
        color: SURFACE2,
      ),
      child: Padding(
        padding: EdgeInsets.all(8.0.r),
        child: Column(
          children: [
            _cardTitle(title),
            SizedBox(height: 20.h),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SURFACE2,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadiusGeometry.circular(8.r),
                        side: BorderSide(color: PRIMARY),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(
                        context,
                      ).push(MaterialPageRoute(builder: (context) => page()));
                    },
                    child: Text(button),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleChangeServer() async {
    final controller = TextEditingController(text: apiClient.baseUrl);
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SURFACE2,
        title: const Text('Server URL'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'http://10.0.2.2:8080'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (url == null || url.isEmpty || url == apiClient.baseUrl || !mounted) {
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      showErrorToast(
        ApiException(code: 'LOCAL', message: 'Enter a URL like http://192.168.1.10:8080'),
      );
      return;
    }
    final previous = apiClient.baseUrl;
    final reachable = await runWithLoader(context, () async {
      await apiClient.setBaseUrl(url);
      return apiClient.ping();
    }, message: 'Checking server');
    if (reachable != true) {
      await apiClient.setBaseUrl(previous);
      showErrorToast(
        ApiException(code: 'LOCAL', message: "Can't reach $url. Kept $previous"),
      );
    } else {
      showSuccessToast('Server changed');
      // The same user id must exist on the new server.
      await setUpProfilePageUi(refresh: true);
    }
    if (mounted) setState(() {});
  }

  Future<void> _handleSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SURFACE2,
        title: const Text('Sign out'),
        content: Text(
          'You can sign in again with your user ID (${user?.id ?? '-'}). '
          'Your journal and AI coach data stay on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Sign out',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // The app shell switches to onboarding once signed out.
    await accountService.signOut();
  }

  Future<void> handleExport() async {
    if (isExporting) return;
    isExporting = true;
    try {
      await dataservice.exportData();
    } catch (e) {
      showErrorToast(e);
    } finally {
      isExporting = false;
    }
  }

  Future<void> handleUpload() async {
    try {
      final result = await FilePicker.platform.pickFiles();
      if (result == null || result.files.single.path == null || !mounted) {
        return;
      }
      final file = File(result.files.single.path!);
      final contents = await file.readAsString();
      if (!mounted) return;
      final done = await runWithLoader(context, () async {
        final jsonData = jsonDecode(contents);
        await dataservice.restoreBackUp(jsonData);
        return true;
      }, message: 'Restoring backup');
      if (done == true) showSuccessToast('Backup restored');
    } catch (e) {
      showErrorToast(e);
    }
  }

  static int _ageFrom(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  static String _activityLabel(ActivityLevel level) => switch (level) {
    ActivityLevel.sedentary => 'Sedentary',
    ActivityLevel.lightlyActive => 'Lightly active',
    ActivityLevel.moderatelyActive => 'Moderately active',
    ActivityLevel.veryActive => 'Very active',
    ActivityLevel.extraActive => 'Extra active',
  };

  validateWeight(String? value) {
    double weight = double.tryParse(value ?? '0') ?? 0;
    if (weight < minimumHumanWeightInKg || weight > maximumHumanWeightInKg) {
      return 'Invalid weight';
    }
  }

  validateHeight(String? value) {
    double height = double.tryParse(value ?? '0') ?? 0;

    if (height < minimumHumanHeightInCm || height > maximumHumanHeightInCm) {
      return 'Invalid height';
    }
  }
}
