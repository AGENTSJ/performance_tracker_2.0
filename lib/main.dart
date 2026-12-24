import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/db.dart';
import 'package:performance_tracker/core/services/account.service.dart';
import 'package:performance_tracker/core/services/config.service.dart';
import 'package:performance_tracker/core/services/log.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/sync/sync.service.dart';
import 'package:performance_tracker/src/features/Dashboard/services/health.service.dart';
import 'package:performance_tracker/src/features/Onboarding/pages/completeProfile.page.dart';
import 'package:performance_tracker/src/features/Onboarding/pages/onboarding.page.dart';
import 'package:performance_tracker/src/features/Onboarding/pages/sessionCheck.page.dart';
import 'package:performance_tracker/src/features/Coach/pages/coach.page.dart';
import 'package:performance_tracker/src/features/Nutrition/pages/nutrition.home.page.dart';
import 'package:performance_tracker/src/features/Workout/pages/training.page.dart';
import 'package:performance_tracker/src/components/bottomBar.dart';
import 'package:performance_tracker/src/features/Dashboard/pages/journey.dashboard.dart';
import 'package:performance_tracker/src/features/Dashboard/pages/profile.page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setUpDependencyInjection();
  await setupHiveDb();
  // Old AI logs are only noise; drop them without delaying startup.
  locator<LogService>().pruneOldLogs().ignore();
  locator<AccountService>().connectApiToAuth();
  // The first screen comes from what is on the device: no network wait.
  locator<AccountService>().start();
  await locator<SyncService>().init();
  var config = locator<ConfigService>();
  await config.setUpTheme();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  MyApp({super.key});
  final config = locator<ConfigService>();
  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: Size(360, 690), // <- your reference design size
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) => ValueListenableBuilder(
        valueListenable: config.darkThemeNotifier,
        builder: (context, value, child) {
          return MaterialApp(
            key:ValueKey(value),
            theme: ThemeData(
              colorSchemeSeed: PRIMARY,
              scaffoldBackgroundColor: BACKGROUND,
              textTheme: ThemeData.light().textTheme.copyWith(
                bodyLarge: TextStyle(color: TEXT_PRIMARY),
                bodyMedium: TextStyle(color: TEXT_PRIMARY),
              ),
            ),
            home: const AuthGate(),
          );
        }
      ),
    );
  }
}

/// Shows the screen for [AccountService.state]: onboarding, the sign-in to
/// restore an account and its first sync, or the app. Signing out goes back
/// to onboarding.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AuthState>(
      valueListenable: locator<AccountService>().state,
      builder: (context, state, _) => switch (state) {
        AuthState.checking => const SessionCheckPage(),
        AuthState.signedOut => const OnboardingPage(),
        AuthState.needsProfile => const CompleteProfilePage(),
        AuthState.signedIn => const MainAppEntry(),
      },
    );
  }
}

class MainAppEntry extends StatefulWidget {
  const MainAppEntry({super.key});

  @override
  State<MainAppEntry> createState() => _MainAppEntryState();
}

class _MainAppEntryState extends State<MainAppEntry> {
  int selectedIndex = 2;

  NutritionModule? nutritionModule;
  TrainingModulePage? trainingModulePage;
  ProfilePageModule? profilePageModule;
  ActivityPage? activityPage;
  CoachPage? coachPage;
  @override
  void initState() {
    super.initState();
    // Warm the user cache and push recent steps from the device; screens
    // load their own data, so neither blocks the UI.
    locator<UserService>().getUserData().ignore();
    locator<HealthService>().syncRecentSteps().ignore();
  }

  _handleIndexChange(int index) {
    if (index > 4) {
      return;
    }
    selectedIndex = index;
    setState(() {});
  }

  getCurrentPage() {
    switch (selectedIndex) {
      case 0:
        nutritionModule ??= NutritionModule();
        return nutritionModule;
      case 1:
        trainingModulePage ??= TrainingModulePage();
        return trainingModulePage;
      case 2:
        activityPage ??= ActivityPage();
        return activityPage;
      case 3:
        coachPage ??= CoachPage();
        return coachPage;
      case 4:
        profilePageModule ??= ProfilePageModule();
        return profilePageModule;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: getCurrentPage(),
      bottomNavigationBar: BottomBar(onIndexChange: _handleIndexChange),
    );
  }
}
