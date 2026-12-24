import 'package:auth0_flutter/auth0_flutter.dart' show WebAuthenticationException;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/services/account.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/features/Onboarding/components/onboarding.components.dart';

/// The sign-in screen for restoring an account that already exists:
/// continue with Google (Auth0). Opened from onboarding.
///
/// Signing in changes [AccountService.state], and the app shell then shows
/// the next screen; this page doesn't navigate itself.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _account = locator<AccountService>();

  bool _busy = false;

  /// Opens the Google login.
  Future<void> _login() async {
    setState(() => _busy = true);
    try {
      await _account.loginWithGoogle();
    } on WebAuthenticationException catch (e) {
      if (!e.isUserCancelledException) {
        showErrorToast(
          ApiException(code: 'LOCAL', message: 'Google sign-in failed: ${e.message}'),
        );
      }
    } catch (e) {
      showErrorToast(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BACKGROUND,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
          children: [
            SizedBox(height: 24.h),
            Image.asset('assets/logo3.1.png', height: 72.h),
            SizedBox(height: 16.h),
            Text(
              'Restore your account',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24.sp,
                fontWeight: FontWeight.w700,
                color: TEXT_PRIMARY,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              'Sign in to bring your nutrition and training data to this '
              'device. Your journal and AI coach stay on each device.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, color: TEXT_SECONDARY),
            ),
            SizedBox(height: 32.h),
            OnboardingButton(
              label: 'Continue with Google',
              icon: FaIcon(FontAwesomeIcons.google, size: 18.sp, color: Colors.white),
              busy: _busy,
              onPressed: _login,
            ),
            SizedBox(height: 10.h),
            TextButton(
              onPressed: _busy ? null : _account.backToOnboarding,
              child: Text(
                'New here? Set up without an account',
                style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
