import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/services/account.service.dart';
import 'package:performance_tracker/src/components/async.components.dart';
import 'package:performance_tracker/src/components/loading.component.dart';

/// Shown at startup and right after login while the backend says whether
/// this login is registered. [AccountService.restoreSession] then switches
/// the app to the right screen. If the server can't be reached, the session
/// is kept and the user can retry (or sign out, e.g. to change the server).
class SessionCheckPage extends StatefulWidget {
  const SessionCheckPage({super.key});

  @override
  State<SessionCheckPage> createState() => _SessionCheckPageState();
}

class _SessionCheckPageState extends State<SessionCheckPage> {
  final _account = locator<AccountService>();
  Object? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (_error != null) setState(() => _error = null);
    try {
      await _account.restoreSession();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      backgroundColor: BACKGROUND,
      body: SafeArea(
        child: error == null
            ? const Center(child: LoadingPage())
            : Column(
                children: [
                  Expanded(child: ErrorRetryView(error: error, onRetry: _check)),
                  TextButton(
                    onPressed: _account.signOut,
                    child: Text(
                      'Sign out',
                      style: TextStyle(color: TEXT_SECONDARY, fontSize: 13.sp),
                    ),
                  ),
                  SizedBox(height: 16.h),
                ],
              ),
      ),
    );
  }
}
