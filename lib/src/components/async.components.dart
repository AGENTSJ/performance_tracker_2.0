import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/src/components/loading.component.dart';

/// A message fit to show the user for [error].
String errorMessage(Object error) {
  if (error is ApiException) return error.userMessage;
  return 'Something went wrong';
}

/// Shows [error] as a toast.
void showErrorToast(Object error) {
  Fluttertoast.showToast(
    msg: errorMessage(error),
    toastLength: Toast.LENGTH_LONG,
    backgroundColor: Colors.red.shade700,
    textColor: Colors.white,
  );
}

void showSuccessToast(String message) {
  Fluttertoast.showToast(msg: message, backgroundColor: PRIMARY, textColor: Colors.white);
}

/// Runs [task] behind a blocking spinner (for saves and deletes). Errors are
/// shown as a toast and give null; otherwise the task's result.
Future<T?> runWithLoader<T>(
  BuildContext context,
  Future<T> Function() task, {
  String? message,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  var open = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
          decoration: BoxDecoration(
            color: SURFACE2,
            borderRadius: BorderRadius.circular(14.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SpinKitThreeBounce(color: PRIMARY, size: 22.sp),
              if (message != null) ...[
                SizedBox(height: 12.h),
                Material(
                  color: Colors.transparent,
                  child: Text(
                    message,
                    style: TextStyle(color: TEXT_SECONDARY, fontSize: 13.sp),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  ).then((_) => open = false);

  try {
    return await task();
  } catch (e) {
    showErrorToast(e);
    return null;
  } finally {
    if (open && navigator.mounted) navigator.pop();
  }
}

/// A centered error with a retry button.
class ErrorRetryView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const ErrorRetryView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final offline = error is ApiException && (error as ApiException).isNetwork;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.cloud_off_rounded : Icons.error_outline_rounded,
              color: TEXT_SECONDARY,
              size: 44.sp,
            ),
            SizedBox(height: 12.h),
            Text(
              errorMessage(error),
              textAlign: TextAlign.center,
              style: TextStyle(color: TEXT_SECONDARY, fontSize: 14.sp),
            ),
            SizedBox(height: 16.h),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: PRIMARY),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loads data with [load] and builds it, showing [LoadingPage] while loading
/// and [ErrorRetryView] on failure.
///
/// Give it a [GlobalKey<AsyncBuilderState<T>>] to call [AsyncBuilderState.reload]
/// from outside (e.g. after a save or on pull-to-refresh).
class AsyncBuilder<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  /// Shown while loading; defaults to [LoadingPage].
  final Widget? loading;

  const AsyncBuilder({
    super.key,
    required this.load,
    required this.builder,
    this.loading,
  });

  @override
  State<AsyncBuilder<T>> createState() => AsyncBuilderState<T>();
}

class AsyncBuilderState<T> extends State<AsyncBuilder<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  /// Loads again. With [silent], the current data stays on screen until the
  /// new data arrives (no spinner).
  Future<void> reload({bool silent = false}) async {
    final future = widget.load();
    if (silent) {
      try {
        await future;
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _future = future);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return widget.loading ?? const Center(child: LoadingPage());
        }
        if (snapshot.hasError) {
          return ErrorRetryView(error: snapshot.error!, onRetry: reload);
        }
        return widget.builder(context, snapshot.data as T);
      },
    );
  }
}
