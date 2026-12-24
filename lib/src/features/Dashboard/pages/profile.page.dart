import 'dart:convert';
import 'dart:io';
import 'package:auth0_flutter/auth0_flutter.dart' show WebAuthenticationException;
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
import 'package:performance_tracker/core/sync/sync.service.dart';
import 'package:performance_tracker/src/components/app_select.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';
import 'package:performance_tracker/src/features/Dashboard/widgets/goals.widget.dart';
import 'package:file_picker/file_picker.dart';
import 'package:performance_tracker/core/services/ai.service.dart';
import 'package:performance_tracker/core/services/key.service.dart';
import 'package:performance_tracker/src/features/Dashboard/pages/AiMangement.page.dart';
import 'package:performance_tracker/src/features/Dashboard/pages/dataManagement.page.dart';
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
  final syncService = locator<SyncService>();

  /// Whether the user is signed in to Google; null until checked.
  bool? _signedIn;

  /// Changes on the device waiting for the next sync; null until counted.
  int? _pendingChanges;
  final aiService = locator<AiService>();
  final keyService = locator<KeyService>();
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

  /// Whether a Gemini API key is saved; null until it has been checked.
  bool? _hasAiKey;

  /// Bumped after a profile save so the goals card recomputes with the new
  /// body.
  int _goalsKey = 0;

  /// Bumped when the form is refilled, so the dropdowns pick up the values.
  int _formVersion = 0;

  @override
  void initState() {
    super.initState();
    setUpProfilePageUi();
    _loadAiKeyStatus();
    _loadSyncStatus();
  }

  Future<void> _loadSyncStatus() async {
    final signedIn = await accountService.isSignedIn();
    final pending = await syncService.pendingCount();
    if (!mounted) return;
    setState(() {
      _signedIn = signedIn;
      _pendingChanges = pending;
    });
  }

  /// Whether [e] is the user closing the Google sign-in.
  static bool _isCancelledLogin(Object e) =>
      e is WebAuthenticationException && e.isUserCancelledException;

  /// Syncs (signing in first if needed); returns whether it worked.
  Future<bool> _handleSync() async {
    try {
      final summary = await syncService.sync();
      showSuccessToast(
        'Synced: ${summary.uploaded} sent, ${summary.downloaded} received',
      );
      await setUpProfilePageUi(refresh: true);
      return true;
    } catch (e) {
      if (!_isCancelledLogin(e)) showErrorToast(e);
      return false;
    } finally {
      _loadSyncStatus();
    }
  }

  Future<void> _handleSignIn() async {
    try {
      await accountService.signIn();
    } catch (e) {
      if (!_isCancelledLogin(e)) showErrorToast(e);
    }
    _loadSyncStatus();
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
      await Future.delayed(
        Duration(milliseconds: WAITING_PERIOD_PAGE_SWITCH_MS),
      );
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

  /// Field style shared by the profile form: an icon on the left and an
  /// optional unit on the right.
  InputDecoration getInputDecoration(
    String label, {
    IconData? icon,
    String? suffix,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.r),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: TEXT_SECONDARY, fontSize: 13.sp),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 18.sp, color: TEXT_SECONDARY),
      suffixText: suffix,
      suffixStyle: TextStyle(color: TEXT_TERTIARY, fontSize: 12.sp),
      filled: true,
      fillColor: SURFACE,
      isDense: true,
      contentPadding: EdgeInsets.fromLTRB(
        icon == null ? 12.w : 0,
        14.h,
        14.w,
        14.h,
      ),
      border: border(BORDER_PRIMARY),
      enabledBorder: border(BORDER_PRIMARY),
      focusedBorder: border(PRIMARY, 1.4),
      errorBorder: border(Colors.redAccent),
      focusedErrorBorder: border(Colors.redAccent, 1.4),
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
                      _backupCard(),
                      SizedBox(height: 20.h),
                      _aiSettingsCard(),
                      SizedBox(height: 20.h),
                      _dataManagementCard(),
                      SizedBox(height: 20.h),
                      const DarkModeToggle(),
                      SizedBox(height: 20.h),
                      _accountCard(),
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
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _profileHeader(),
            Padding(
              padding: EdgeInsets.all(14.r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sectionLabel("Personal details"),
                  SizedBox(height: 10.h),
                  TextFormField(
                    decoration: getInputDecoration(
                      "Name",
                      icon: Icons.person_outline_rounded,
                    ),
                    style: TextStyle(fontSize: 14.sp, color: TEXT_PRIMARY),
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8.r),
                          onTap: _pickDateOfBirth,
                          child: InputDecorator(
                            decoration: getInputDecoration(
                              "Date of birth",
                              icon: Icons.cake_outlined,
                            ),
                            child: Text(
                              _dateOfBirth == null
                                  ? 'Pick'
                                  : MaterialLocalizations.of(
                                      context,
                                    ).formatShortDate(_dateOfBirth!),
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: TEXT_PRIMARY,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: AppSelectFormField<Gender>(
                          key: ValueKey('gender-$_formVersion'),
                          value: _selectedGender,
                          decoration: getInputDecoration(
                            "Gender",
                            icon: Icons.wc_rounded,
                          ),
                          items: [
                            for (final gender in Gender.values)
                              AppSelectItem(
                                value: gender,
                                label:
                                    gender.name[0].toUpperCase() +
                                    gender.name.substring(1),
                              ),
                          ],
                          onChanged: (genderVal) {
                            if (genderVal != null) _selectedGender = genderVal;
                          },
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 18.h),
                  _sectionLabel("Body & activity"),
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          validator: (value) => validateHeight(value),
                          decoration: getInputDecoration(
                            "Height",
                            icon: Icons.height_rounded,
                            suffix: "cm",
                          ),
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: TEXT_PRIMARY,
                          ),
                          controller: heightController,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: TextFormField(
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          validator: (value) => validateWeight(value),
                          decoration: getInputDecoration(
                            "Weight",
                            icon: Icons.monitor_weight_outlined,
                            suffix: "kg",
                          ),
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: TEXT_PRIMARY,
                          ),
                          controller: weightController,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  AppSelectFormField<ActivityLevel>(
                    key: ValueKey('activity-$_formVersion'),
                    value: _selectedActivity,
                    decoration: getInputDecoration(
                      "Activity level",
                      icon: Icons.directions_run_rounded,
                    ),
                    items: [
                      for (final level in ActivityLevel.values)
                        AppSelectItem(
                          value: level,
                          label: _activityLabel(level),
                        ),
                    ],
                    onChanged: (level) {
                      if (level != null) _selectedActivity = level;
                    },
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    child: isUserFormUpdated
                        ? Padding(
                            padding: EdgeInsets.only(top: 14.h),
                            child: _profileActions(),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Avatar, name and email, with age and BMI from the form's values.
  Widget _profileHeader() {
    final height = double.tryParse(heightController.text) ?? user?.height ?? 0;
    final weight = double.tryParse(weightController.text) ?? user?.weight ?? 0;
    final bmi = height > 0 ? weight / ((height / 100) * (height / 100)) : null;
    final name = nameController.text.trim().isEmpty
        ? (user?.name ?? '')
        : nameController.text.trim();

    return Container(
      padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 16.h),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PRIMARY.withValues(alpha: 0.14),
            PRIMARY.withValues(alpha: 0.02),
          ],
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 84.r,
            height: 84.r,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  width: 76.r,
                  height: 76.r,
                  decoration: BoxDecoration(
                    color: PRIMARY,
                    shape: BoxShape.circle,
                    border: Border.all(color: SURFACE2, width: 3),
                  ),
                ),
                if (user?.gender == Gender.female)
                  avatarService.getGreetingAvatar(width: 84.r, height: 84.r)
                else
                  avatarService.getMaleAvatar(width: 84.r, height: 84.r),
              ],
            ),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w700,
                    color: TEXT_PRIMARY,
                  ),
                ),
                if ((user?.email ?? '').isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  Text(
                    user!.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
                  ),
                ],
                SizedBox(height: 10.h),
                Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: [
                    if (_dateOfBirth != null)
                      _chip(
                        Icons.cake_outlined,
                        "${_ageFrom(_dateOfBirth!)} yrs",
                      ),
                    if (bmi != null && bmi.isFinite)
                      _chip(
                        Icons.monitor_heart_outlined,
                        "BMI ${bmi.toStringAsFixed(1)}",
                      ),
                    _chip(
                      Icons.directions_run_rounded,
                      _activityLabel(_selectedActivity),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 12.sp,
      fontWeight: FontWeight.w600,
      color: TEXT_SECONDARY,
      letterSpacing: 0.3,
    ),
  );

  Widget _profileActions() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8.r),
    );
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _discardProfile,
            style: OutlinedButton.styleFrom(
              foregroundColor: TEXT_PRIMARY,
              side: BorderSide(color: BORDER_PRIMARY),
              padding: EdgeInsets.symmetric(vertical: 12.h),
              shape: shape,
            ),
            child: const Text('Discard'),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                _saveUserData();
              } else {
                showErrorToast(
                  ApiException(code: 'LOCAL', message: 'Error in values'),
                );
              }
            },
            icon: Icon(Icons.check_rounded, size: 18.sp),
            label: const Text('Save profile'),
            style: FilledButton.styleFrom(
              backgroundColor: PRIMARY,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 12.h),
              shape: shape,
            ),
          ),
        ),
      ],
    );
  }

  /// Puts the saved profile back in the form.
  void _discardProfile() {
    FocusScope.of(context).unfocus();
    if (user == null) return;
    setState(() => _fillForm(user!));
  }

  Widget _cardTitle(String title) => Row(
    children: [
      Text(
        title,
        style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15.sp),
      ),
    ],
  );

  /// Sign-in and sync. The data lives on this device; signing in is only
  /// needed to sync it with the cloud.
  Widget _accountCard() {
    final signedIn = _signedIn ?? false;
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
            _cardTitle("Account & sync"),
            SizedBox(height: 12.h),
            _infoRow(
              "Google",
              signedIn ? (user?.email ?? '-') : 'Not signed in',
            ),
            ValueListenableBuilder<DateTime?>(
              valueListenable: syncService.lastSynced,
              builder: (context, last, _) => _infoRow(
                "Last sync",
                last == null ? 'Never' : _syncTime(last),
              ),
            ),
            _infoRow(
              "Unsynced",
              _pendingChanges == null ? '-' : '$_pendingChanges changes',
            ),
            SizedBox(height: 6.h),
            Text(
              "Your data is kept on this device and works offline. Sync "
              "sends it to the cloud and brings back changes from your "
              "other devices; it asks you to sign in with Google. Your "
              "journal and AI coach data stay on this device.",
              style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
            ),
            SizedBox(height: 12.h),
            SizedBox(
              width: double.infinity,
              child: ValueListenableBuilder<bool>(
                valueListenable: syncService.syncing,
                builder: (context, syncing, _) => FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: PRIMARY,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                  ),
                  onPressed: syncing ? null : _handleSync,
                  icon: syncing
                      ? SizedBox(
                          width: 16.r,
                          height: 16.r,
                          child: const CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded),
                  label: Text(syncing ? "Syncing..." : "Sync now"),
                ),
              ),
            ),
            SizedBox(height: 8.h),
            SizedBox(
              width: double.infinity,
              child: signedIn
                  ? OutlinedButton.icon(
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
                    )
                  : OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      onPressed: _handleSignIn,
                      icon: const FaIcon(FontAwesomeIcons.google, size: 16),
                      label: const Text("Sign in with Google"),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  static String _syncTime(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.day}/${t.month}/${t.year} ${two(t.hour)}:${two(t.minute)}';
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

  /// Backs up and restores what stays on this device (journal, AI coach
  /// chats and reports) as a file.
  Widget _backupCard() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8.r),
    );
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Padding(
        padding: EdgeInsets.all(14.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _cardIcon(Icons.settings_backup_restore_rounded),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _cardTitle("Backup"),
                      SizedBox(height: 2.h),
                      Text(
                        "Save or restore what's kept on this device",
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
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                color: SURFACE,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: BORDER_PRIMARY),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Included in the backup",
                    style: TextStyle(color: TEXT_SECONDARY, fontSize: 11.sp),
                  ),
                  SizedBox(height: 8.h),
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      _chip(Icons.menu_book_rounded, "Journal"),
                      _chip(Icons.chat_bubble_outline_rounded, "Coach chats"),
                      _chip(Icons.insights_rounded, "Reports"),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      Icon(
                        Icons.cloud_done_outlined,
                        size: 14.sp,
                        color: SUCCESS,
                      ),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Text(
                          "Nutrition and training data is already in the cloud.",
                          style: TextStyle(
                            color: TEXT_SECONDARY,
                            fontSize: 11.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: handleUpload,
                    icon: Icon(Icons.file_open_outlined, size: 18.sp),
                    label: const Text('Import'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TEXT_PRIMARY,
                      side: BorderSide(color: BORDER_PRIMARY),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: shape,
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isExporting ? null : handleExport,
                    icon: isExporting
                        ? SizedBox(
                            width: 14.r,
                            height: 14.r,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: PRIMARY,
                            ),
                          )
                        : Icon(Icons.save_alt_rounded, size: 18.sp),
                    label: const Text('Export'),
                    style: FilledButton.styleFrom(
                      backgroundColor: PRIMARY.withValues(alpha: 0.12),
                      foregroundColor: PRIMARY,
                      disabledBackgroundColor: PRIMARY.withValues(alpha: 0.06),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: shape,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: PRIMARY.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: PRIMARY),
          SizedBox(width: 4.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: PRIMARY,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAiKeyStatus() async {
    final key = await keyService.getAiApiKey() ?? '';
    if (!mounted) return;
    setState(() => _hasAiKey = key.isNotEmpty);
  }

  Future<void> _openAiSettings() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AimangementPage()));
    // The key may have been added, replaced or removed there.
    _loadAiKeyStatus();
  }

  void _openDataManagement(DataManagementTab tab) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DataManagementPage(initialTab: tab)),
    );
  }

  /// Key status and the models each agent uses, at a glance; taps through to
  /// the AI settings page.
  Widget _aiSettingsCard() {
    final hasKey = _hasAiKey;
    return Material(
      color: SURFACE2,
      borderRadius: BorderRadius.circular(8.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(8.r),
        onTap: _openAiSettings,
        child: Padding(
          padding: EdgeInsets.all(14.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _cardIcon(Icons.auto_awesome_rounded),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardTitle("AI Settings"),
                        SizedBox(height: 2.h),
                        Text(
                          "API key, models and activity logs",
                          style: TextStyle(
                            color: TEXT_SECONDARY,
                            fontSize: 12.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasKey != null)
                    _statusPill(
                      hasKey ? "Key saved" : "No key",
                      hasKey ? SUCCESS : ACCENT,
                    ),
                ],
              ),
              SizedBox(height: 14.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: SURFACE,
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: BORDER_PRIMARY),
                ),
                child: Column(
                  children: [
                    _modelRow(
                      Icons.chat_bubble_outline_rounded,
                      "Chat model",
                      aiService.selectedModelNotifier,
                    ),
                    Divider(height: 1, thickness: 1, color: BORDER_SECONDARY),
                    _modelRow(
                      FontAwesomeIcons.gears,
                      "Act model",
                      aiService.selectedActModelNotifier,
                    ),
                  ],
                ),
              ),
              if (hasKey == false) ...[
                SizedBox(height: 10.h),
                Text(
                  "Add a Gemini API key to use the coach, AI food creator and "
                  "summaries.",
                  style: TextStyle(color: ACCENT, fontSize: 12.sp),
                ),
              ],
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    "Open settings",
                    style: TextStyle(
                      color: PRIMARY,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: PRIMARY,
                    size: 20.sp,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modelRow(IconData icon, String label, ValueNotifier<String> model) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        children: [
          Icon(icon, size: 14.sp, color: TEXT_SECONDARY),
          SizedBox(width: 8.w),
          Text(
            label,
            style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: ValueListenableBuilder<String>(
              valueListenable: model,
              builder: (context, value, _) => Text(
                AiService.modelLabel(value),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: PRIMARY,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Foods and journeys, each opening its tab of the data management page.
  Widget _dataManagementCard() {
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Padding(
        padding: EdgeInsets.all(14.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _cardIcon(Icons.folder_open_rounded),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _cardTitle("Data Management"),
                      SizedBox(height: 2.h),
                      Text(
                        "Your food library and journeys",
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
            Container(
              decoration: BoxDecoration(
                color: SURFACE,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: BORDER_PRIMARY),
              ),
              child: Column(
                children: [
                  _dataRow(
                    Icons.restaurant_menu_rounded,
                    "Foods",
                    "Search and delete foods you created",
                    DataManagementTab.food,
                  ),
                  Divider(height: 1, thickness: 1, color: BORDER_SECONDARY),
                  _dataRow(
                    Icons.flag_rounded,
                    "Journeys",
                    "Your active journey and past journeys",
                    DataManagementTab.journey,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dataRow(
    IconData icon,
    String title,
    String subtitle,
    DataManagementTab tab,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8.r),
        onTap: () => _openDataManagement(tab),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
          child: Row(
            children: [
              Icon(icon, size: 18.sp, color: PRIMARY),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: TEXT_PRIMARY,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      style: TextStyle(color: TEXT_SECONDARY, fontSize: 11.sp),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: TEXT_SECONDARY,
                size: 20.sp,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardIcon(IconData icon) {
    return Container(
      padding: EdgeInsets.all(9.r),
      decoration: BoxDecoration(
        color: PRIMARY.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Icon(icon, color: PRIMARY, size: 18.sp),
    );
  }

  Widget _statusPill(String label, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.r,
            height: 6.r,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(width: 5.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Signing out removes the account's data from this device, so it first
  /// offers to sync what hasn't been sent yet.
  Future<void> _handleSignOut() async {
    final pending = _pendingChanges ?? 0;
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SURFACE2,
        title: const Text('Sign out'),
        content: Text(
          'Signing out removes your nutrition and training data from this '
          'device; sign in again to bring it back from the cloud. '
          '${pending > 0 ? 'You have $pending changes not synced yet: sync first to keep them. ' : ''}'
          'Your journal and AI coach data stay on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('signOut'),
            child: const Text(
              'Sign out',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('sync'),
            child: const Text('Sync and sign out'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    if (choice == 'sync' && !await _handleSync()) return;
    // The app shell switches to onboarding once signed out.
    await accountService.signOut();
  }

  Future<void> handleExport() async {
    if (isExporting) return;
    setState(() => isExporting = true);
    try {
      await dataservice.exportData();
    } catch (e) {
      showErrorToast(e);
    } finally {
      if (mounted) setState(() => isExporting = false);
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
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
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
