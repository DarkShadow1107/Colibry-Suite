import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/data_cache.dart';
import '../services/phone_utils.dart';
import '../services/theme_service.dart';
import '../services/theme_colors.dart';
import 'edit_contact_screen.dart';

class CallEndScreen extends StatefulWidget {
  final String name;
  final String number;
  final Duration callDuration;
  final VoidCallback? onDismiss;
  final VoidCallback? onCallBack;

  const CallEndScreen({
    super.key,
    required this.name,
    required this.number,
    required this.callDuration,
    this.onDismiss,
    this.onCallBack,
  });

  @override
  State<CallEndScreen> createState() => _CallEndScreenState();
}

class _CallEndScreenState extends State<CallEndScreen>
    with TickerProviderStateMixin {
  static const Duration _autoCloseAfter = Duration(seconds: 5);

  late AnimationController _controller;
  late AnimationController _countdownController;
  late Animation<double> _fade;
  late Animation<double> _scale;
  bool _showUnknownActions = false;
  Timer? _autoDismissTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _countdownController = AnimationController(
      vsync: this,
      duration: _autoCloseAfter,
    );
    _fade = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _scale = Tween<double>(
      begin: 0.85,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();
    _checkUnknownNumber();
    _startAutoDismiss();
  }

  void _checkUnknownNumber() {
    final contactName = dataCache.findContactName(widget.number);
    _showUnknownActions = contactName == null || contactName.isEmpty;
  }

  /// The post-call summary is transient, like the one in the stock dialers:
  /// show it for five seconds, then close the whole call surface (including
  /// the task that was opened over the lock screen).
  void _startAutoDismiss() {
    _autoDismissTimer?.cancel();
    _countdownController.forward(from: 0);
    _autoDismissTimer = Timer(_autoCloseAfter, () {
      if (mounted) widget.onDismiss?.call();
    });
  }

  /// Any interaction keeps the summary on screen so Save/Block/Message are
  /// never yanked away while the user is reaching for them.
  void _cancelAutoDismiss() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    _countdownController.stop();
    _countdownController.value = 1;
  }

  String _normalizeNumber(String raw) {
    var cleaned = raw.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.startsWith('+')) {
      return '+${cleaned.substring(1).replaceAll(RegExp(r'[^0-9]'), '')}';
    }
    return cleaned.replaceAll(RegExp(r'[^0-9]'), '');
  }

  Future<void> _blockNumber(String number) async {
    final prefs = await SharedPreferences.getInstance();
    const blockedKey = 'flutter.blocked_numbers';
    final current = prefs.getStringList(blockedKey) ?? [];
    final normalized = _normalizeNumber(number);
    if (!current.contains(normalized)) {
      current.add(normalized);
    }
    await prefs.setStringList(blockedKey, current);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _countdownController.dispose();
    _controller.dispose();
    super.dispose();
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _callBack() async {
    _cancelAutoDismiss();
    widget.onCallBack?.call();
  }

  Future<void> _message() async {
    _cancelAutoDismiss();
    await PhoneUtils.sendSms(widget.number);
    widget.onDismiss?.call();
  }

  void _dismiss() {
    _cancelAutoDismiss();
    widget.onDismiss?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = themeService.accentColor;
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.callEndBg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withAlpha(isDark ? 30 : 20),
                      border: Border.all(
                        color: accent.withAlpha(isDark ? 100 : 60),
                        width: 3,
                      ),
                    ),
                    child: Icon(
                      Icons.call_end_rounded,
                      color: accent,
                      size: 44,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Call Ended',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.name,
                    style: TextStyle(color: colors.textSecondary, fontSize: 20),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.number,
                    style: TextStyle(color: colors.textHint, fontSize: 15),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.callInactive,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 18,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _fmt(widget.callDuration),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _btn(
                        Icons.call,
                        'Call Back',
                        colors.success,
                        _callBack,
                        colors,
                      ),
                      const SizedBox(width: 32),
                      _btn(Icons.message, 'Message', colors.accent, _message, colors),
                    ],
                  ),
                  if (_showUnknownActions) ...[
                    const SizedBox(height: 32),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _btn(
                          Icons.person_add,
                          'Save Contact',
                          Colors.green,
                          () {
                            _cancelAutoDismiss();
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder:
                                    (context, animation, secondaryAnimation) =>
                                        EditContactScreen(
                                          initialNumber: widget.number,
                                          isNew: true,
                                        ),
                                transitionsBuilder:
                                    (
                                      context,
                                      animation,
                                      secondaryAnimation,
                                      child,
                                    ) => SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(1, 0),
                                        end: Offset.zero,
                                      ).animate(
                                        CurvedAnimation(
                                          parent: animation,
                                          curve: Curves.easeOutCubic,
                                        ),
                                      ),
                                      child: child,
                                    ),
                              ),
                            );
                          },
                          colors,
                        ),
                        const SizedBox(width: 24),
                        _btn(Icons.block, 'Block Number', Colors.red, () async {
                          _cancelAutoDismiss();
                          final messenger = ScaffoldMessenger.of(context);
                          await _blockNumber(widget.number);
                          if (mounted) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text('${widget.number} blocked'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }, colors),
                        const SizedBox(width: 24),
                        _btn(
                          Icons.close,
                          'Do Nothing',
                          Colors.grey,
                          _dismiss,
                          colors,
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 40),
                  TextButton(
                    onPressed: _dismiss,
                    child: Text(
                      'Close',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  AnimatedBuilder(
                    animation: _countdownController,
                    builder: (context, _) {
                      final remaining = 1 - _countdownController.value;
                      return SizedBox(
                        width: 88,
                        height: 3,
                        child:
                            remaining <= 0
                                ? null
                                : ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: remaining,
                                    backgroundColor: colors.callInactive,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      colors.textHint,
                                    ),
                                  ),
                                ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _btn(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
    AppSemanticColors colors,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: color.withAlpha(25),
              shape: BoxShape.circle,
              border: Border.all(color: color.withAlpha(80)),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(color: colors.textPrimary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
