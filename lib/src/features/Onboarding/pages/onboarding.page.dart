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

/// The login screen: continue with Google (Auth0), and the server to use.
///
/// Logging in changes [AccountService.state], and the app shell then shows
/// the next screen; this page doesn't navigate itself.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _api = locator<ApiClient>();
  final _account = locator<AccountService>();
  final _formKey = GlobalKey<FormState>();

  late final _serverController = TextEditingController(text: _api.baseUrl);

  bool _busy = false;
  bool _checkingServer = false;
  bool? _serverReachable;

  @override
  void dispose() {
    _serverController.dispose();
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

  /// Saves the server URL, then opens the Google login.
  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await _api.setBaseUrl(_serverController.text);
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
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
            children: [
              SizedBox(height: 24.h),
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
              SizedBox(height: 32.h),
              OnboardingButton(
                label: 'Continue with Google',
                icon: FaIcon(FontAwesomeIcons.google, size: 18.sp, color: Colors.white),
                busy: _busy,
                onPressed: _login,
              ),
              SizedBox(height: 10.h),
              Text(
                'New here? The same button creates your account.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.sp, color: TEXT_SECONDARY),
              ),
              SizedBox(height: 32.h),
              ..._serverFields(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _serverFields() => [
    const OnboardingSection('Server'),
    TextFormField(
      controller: _serverController,
      keyboardType: TextInputType.url,
      decoration: onboardingInputDecoration(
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
                  child: CircularProgressIndicator(strokeWidth: 2, color: PRIMARY),
                )
              : Icon(Icons.wifi_tethering, color: PRIMARY),
          label: Text('Test connection', style: TextStyle(color: PRIMARY)),
        ),
        if (_serverReachable != null) ...[
          Icon(
            _serverReachable! ? Icons.check_circle : Icons.cancel,
            color: _serverReachable! ? SUCCESS : ACCENT,
            size: 18.sp,
          ),
          SizedBox(width: 4.w),
          Text(
            _serverReachable! ? 'Connected' : 'Not reachable',
            style: TextStyle(color: TEXT_SECONDARY, fontSize: 12.sp),
          ),
        ],
      ],
    ),
  ];
}
