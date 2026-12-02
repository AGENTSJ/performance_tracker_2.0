import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.ui.dart';
import 'package:performance_tracker/core/services/ai.service.dart';
import 'package:performance_tracker/core/services/key.service.dart';

/// The Gemini API key: shows whether one is saved (masked), lets the user
/// test, replace or remove it, or enter a new one.
class ApiKeyWidget extends StatefulWidget {
  /// Called after the key is saved or removed.
  final VoidCallback? onKeyChanged;
  const ApiKeyWidget({super.key, this.onKeyChanged});

  @override
  State<ApiKeyWidget> createState() => _ApiKeyWidgetState();
}

enum _TestState { idle, testing, ok, failed }

class _ApiKeyWidgetState extends State<ApiKeyWidget> {
  final _controller = TextEditingController();
  final keyService = locator<KeyService>();
  final aiService = locator<AiService>();

  /// The saved key, '' when there is none; null while loading.
  String? _savedKey;
  bool _editing = false;
  bool _obscure = true;
  bool _saving = false;
  _TestState _test = _TestState.idle;
  int _modelCount = 0;

  @override
  void initState() {
    super.initState();
    _loadKey();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadKey() async {
    final key = await keyService.getAiApiKey() ?? '';
    if (!mounted) return;
    setState(() {
      _savedKey = key;
      _editing = key.isEmpty;
    });
  }

  bool get _hasKey => (_savedKey ?? '').isNotEmpty;

  /// "AIza••••••••Xy9Q": enough to recognise a key without showing it.
  String get _maskedKey {
    final key = _savedKey ?? '';
    if (key.length <= 8) return '•' * key.length;
    return '${key.substring(0, 4)}${'•' * 8}${key.substring(key.length - 4)}';
  }

  Future<void> _save() async {
    final value = _controller.text.trim();
    if (value.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await keyService.addAiApiKey(value);
      _controller.clear();
      _savedKey = value;
      _editing = false;
      _obscure = true;
      _test = _TestState.idle;
      Fluttertoast.showToast(msg: 'API key saved');
      widget.onKeyChanged?.call();
    } catch (e) {
      Fluttertoast.showToast(msg: "Couldn't save the key");
    }
    if (!mounted) return;
    setState(() => _saving = false);
    // Check it right away so a mistyped key shows up now, not mid-chat.
    if (_hasKey) _testKey();
  }

  Future<void> _testKey() async {
    setState(() => _test = _TestState.testing);
    final models = await aiService.fetchAvailableModels();
    if (!mounted) return;
    setState(() {
      _modelCount = models.length;
      _test = models.isEmpty ? _TestState.failed : _TestState.ok;
    });
  }

  Future<void> _confirmRemove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CONT_BACKGROUND,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('Remove API key?', style: TextStyle(color: TEXT_PRIMARY)),
        content: Text(
          'The coach, AI food creator and reports stop working until you '
          'add a key again.',
          style: TextStyle(color: TEXT_SECONDARY, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: ACCENT,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    keyService.removeAiApiKey();
    setState(() {
      _savedKey = '';
      _editing = true;
      _test = _TestState.idle;
    });
    widget.onKeyChanged?.call();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return;
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SURFACE2,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: BORDER_PRIMARY),
      ),
      padding: EdgeInsets.all(16.r),
      child: _savedKey == null
          ? SizedBox(
              height: 60.h,
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2, color: PRIMARY),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(),
                SizedBox(height: 14.h),
                if (_editing) _entry() else _savedView(),
              ],
            ),
    );
  }

  Widget _header() {
    final connected = _hasKey;
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(9.r),
          decoration: BoxDecoration(
            color: PRIMARY.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(Icons.key_rounded, color: PRIMARY, size: 18.sp),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Gemini API key',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                  color: TEXT_PRIMARY,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                'Encrypted and kept only on this device',
                style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY),
              ),
            ],
          ),
        ),
        _statusPill(
          connected ? 'Saved' : 'Not set',
          connected ? SUCCESS : TEXT_TERTIARY,
        ),
      ],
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

  Widget _savedView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: SURFACE,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: BORDER_PRIMARY),
          ),
          child: Text(
            _maskedKey,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 14.sp,
              letterSpacing: 1,
              color: TEXT_PRIMARY,
            ),
          ),
        ),
        if (_test != _TestState.idle) ...[
          SizedBox(height: 10.h),
          _testResult(),
        ],
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(
              child: _actionButton(
                icon: Icons.wifi_tethering_rounded,
                label: 'Test',
                onPressed: _test == _TestState.testing ? null : _testKey,
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _actionButton(
                icon: Icons.edit_rounded,
                label: 'Replace',
                onPressed: () => setState(() => _editing = true),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _actionButton(
                icon: Icons.delete_outline_rounded,
                label: 'Remove',
                color: ACCENT,
                onPressed: _confirmRemove,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _testResult() {
    final (IconData icon, Color color, String text) = switch (_test) {
      _TestState.testing => (
        Icons.hourglass_top_rounded,
        TEXT_SECONDARY,
        'Checking the key…',
      ),
      _TestState.ok => (
        Icons.check_circle_rounded,
        SUCCESS,
        'Key works · $_modelCount models available',
      ),
      _ => (
        Icons.error_outline_rounded,
        ACCENT,
        "Couldn't reach Gemini with this key. Check it and your connection.",
      ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16.sp, color: color),
        SizedBox(width: 6.w),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 12.sp, color: color)),
        ),
      ],
    );
  }

  Widget _entry() {
    final canSave = _controller.text.trim().isNotEmpty && !_saving;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10.r),
      borderSide: BorderSide(color: BORDER_PRIMARY),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _controller,
          obscureText: _obscure,
          autocorrect: false,
          enableSuggestions: false,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
          style: TextStyle(fontSize: 14.sp, color: TEXT_PRIMARY),
          decoration: InputDecoration(
            hintText: 'Paste your API key',
            hintStyle: TextStyle(color: TEXT_TERTIARY, fontSize: 14.sp),
            filled: true,
            fillColor: SURFACE,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 12.w,
              vertical: 13.h,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(color: PRIMARY, width: 1.4),
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Paste',
                  onPressed: _paste,
                  icon: Icon(
                    Icons.content_paste_rounded,
                    size: 18.sp,
                    color: TEXT_SECONDARY,
                  ),
                ),
                IconButton(
                  tooltip: _obscure ? 'Show' : 'Hide',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18.sp,
                    color: TEXT_SECONDARY,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          'Create a free key in Google AI Studio (aistudio.google.com/apikey).',
          style: TextStyle(fontSize: 11.sp, color: TEXT_SECONDARY, height: 1.4),
        ),
        SizedBox(height: 12.h),
        Row(
          children: [
            if (_hasKey) ...[
              Expanded(
                child: _actionButton(
                  icon: Icons.close_rounded,
                  label: 'Cancel',
                  onPressed: () => setState(() {
                    _editing = false;
                    _controller.clear();
                  }),
                ),
              ),
              SizedBox(width: 8.w),
            ],
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: canSave ? _save : null,
                icon: _saving
                    ? SizedBox(
                        width: 14.r,
                        height: 14.r,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(Icons.check_rounded, size: 18.sp),
                label: const Text('Save key'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PRIMARY,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: PRIMARY.withValues(alpha: 0.35),
                  disabledForegroundColor: Colors.white70,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    Color? color,
  }) {
    final fg = color ?? TEXT_PRIMARY;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16.sp),
      label: Text(label, style: TextStyle(fontSize: 12.sp)),
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: BORDER_PRIMARY),
        padding: EdgeInsets.symmetric(vertical: 11.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.r),
        ),
      ),
    );
  }
}
