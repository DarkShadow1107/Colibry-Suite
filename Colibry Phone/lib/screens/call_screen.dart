import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'call_end_screen.dart';
import '../services/call_service.dart';
import '../services/phone_utils.dart';
import '../services/theme_service.dart';
import '../services/theme_colors.dart';

enum CallState { dialing, ringing, connected, ended }

class CallScreen extends StatefulWidget {
  final String name;
  final String number;
  final Color? contactColor;
  final Uint8List? contactPhoto;
  final bool isIncoming;
  final void Function(Duration duration)? onCallEnded;

  const CallScreen({
    super.key,
    required this.name,
    required this.number,
    this.contactColor,
    this.contactPhoto,
    this.isIncoming = false,
    this.onCallEnded,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  bool _isMuted = false;
  bool _isSpeaker = false;
  bool _isOnHold = false;
  bool _showKeypad = false;
  bool _isEnding = false;
  bool _requestingCallAction = false;
  late AnimationController _pulseController;
  late AnimationController _bgController;
  String _dtmfInput = '';
  int _callSeconds = 0;
  CallState _callState = CallState.dialing;
  Timer? _callTimer;
  StreamSubscription? _callStateSubscription;
  StreamSubscription<bool>? _speakerSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final nativeState = callService.currentState;
    _isSpeaker = callService.speakerActive;
    _speakerSubscription = callService.onSpeakerChanged.listen((speaker) {
      if (mounted && _isSpeaker != speaker) setState(() => _isSpeaker = speaker);
    });
    _callState = switch (nativeState) {
      NativeCallState.active || NativeCallState.holding => CallState.connected,
      NativeCallState.ringing => CallState.ringing,
      _ => widget.isIncoming ? CallState.ringing : CallState.dialing,
    };
    _isOnHold = nativeState == NativeCallState.holding;
    _callSeconds = _elapsedSeconds();
    final speed = themeService.animSpeed.clamp(0.5, 2.0);
    _pulseController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (1500 / speed).round()),
    );
    _bgController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (4000 / speed).round()),
    );
    _callStateSubscription = callService.onCallStateChanged.listen((state) {
      if (!mounted) return;
      if (state == NativeCallState.disconnected) {
        _completeCall();
      } else if (state == NativeCallState.active) {
        if (_callState != CallState.connected || _isOnHold) {
          setState(() {
            _callState = CallState.connected;
            _isOnHold = false;
            _callSeconds = _elapsedSeconds();
          });
          HapticFeedback.mediumImpact();
        }
      } else if (state == NativeCallState.holding) {
        setState(() {
          _callState = CallState.connected;
          _isOnHold = true;
        });
      } else if (state == NativeCallState.ringing &&
          _callState == CallState.dialing) {
        setState(() => _callState = CallState.ringing);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateEffects();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _updateEffects();

  int _elapsedSeconds() {
    final started = callService.connectedAt;
    if (started == null) return 0;
    return DateTime.now().difference(started).inSeconds.clamp(0, 10000000);
  }

  void _updateEffects() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final visible =
        (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        TickerMode.of(context);
    final motion = visible && !MediaQuery.disableAnimationsOf(context);
    if (motion) {
      if (!_pulseController.isAnimating) _pulseController.repeat(reverse: true);
      if (!_bgController.isAnimating) _bgController.repeat();
    } else {
      _pulseController.stop();
      _bgController.stop();
    }
    if (!visible) {
      _callTimer?.cancel();
      _callTimer = null;
      return;
    }
    _callTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _callState != CallState.connected) return;
      final seconds = _elapsedSeconds();
      if (seconds != _callSeconds) setState(() => _callSeconds = seconds);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _callStateSubscription?.cancel();
    _speakerSubscription?.cancel();
    _callTimer?.cancel();
    _pulseController.dispose();
    _bgController.dispose();
    super.dispose();
  }

  Future<bool> _answerCall() async {
    if (_requestingCallAction) return false;
    _requestingCallAction = true;
    bool answered = false;
    try {
      answered = await callService.answerCall();
    } finally {
      _requestingCallAction = false;
    }
    if (!mounted) return answered;
    if (!answered) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The call could not be answered')),
      );
    }
    return answered;
  }

  Future<bool> _rejectCall() async {
    if (_requestingCallAction) return false;
    _requestingCallAction = true;
    bool rejected = false;
    try {
      rejected = await callService.rejectCall();
    } finally {
      _requestingCallAction = false;
    }
    if (!mounted) return rejected;
    if (!rejected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The call could not be declined')),
      );
    }
    return rejected;
  }

  Future<void> _endCall() async {
    if (_isEnding || _requestingCallAction) return;
    _requestingCallAction = true;
    bool ended = false;
    try {
      ended = await callService.endCall();
    } finally {
      _requestingCallAction = false;
    }
    if (!ended && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to end the call')));
    }
  }

  void _completeCall() {
    if (_isEnding) return;
    _isEnding = true;
    _showEnded(Duration(seconds: _callSeconds));
  }

  void _showEnded(Duration dur) {
    HapticFeedback.mediumImpact();
    if (widget.onCallEnded != null) {
      widget.onCallEnded!(dur);
    } else {
      _navigateToCallEnd(dur);
    }
  }

  void _navigateToCallEnd(Duration dur) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder:
            (_, __, ___) => CallEndScreen(
              name: widget.name,
              number: widget.number,
              callDuration: dur,
              onDismiss: () => Navigator.of(context).pop(),
              onCallBack: () async {
                if (!mounted) return;
                final clean = PhoneUtils.cleanPhoneNumber(widget.number);
                await PhoneUtils.makeCall(clean);
                if (mounted) Navigator.of(context).pop();
              },
            ),
        transitionsBuilder:
            (_, animation, __, child) =>
                FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  void _toggleKeypad() => setState(() => _showKeypad = !_showKeypad);
  void _addDTMF(String d) {
    setState(() => _dtmfInput += d);
    callService.sendDtmf(d);
  }

  void _backspaceDTMF() {
    if (_dtmfInput.isEmpty) return;
    setState(
      () => _dtmfInput = _dtmfInput.substring(0, _dtmfInput.length - 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final baseColor = widget.contactColor ?? colors.accent;

    return Scaffold(
      backgroundColor: colors.scaffold,
      body: Stack(
        children: [
          Positioned.fill(child: _buildCallBackground(colors, baseColor)),
          if (themeService.isFrostedGlass)
            Positioned.fill(child: _buildFrostedOverlay(colors)),
          SafeArea(
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 40),
                    _buildAvatar(baseColor, colors),
                    const SizedBox(height: 16),
                    _buildStatusChip(colors),
                    const SizedBox(height: 8),
                    Text(
                      widget.name,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.number,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                    if (_dtmfInput.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _dtmfInput,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 20,
                                letterSpacing: 3,
                              ),
                            ),
                            const SizedBox(width: 10),
                            GestureDetector(
                              onTap: _backspaceDTMF,
                              child: Icon(
                                Icons.backspace_outlined,
                                color: colors.textSecondary,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Spacer(),
                    if (_callState == CallState.dialing ||
                        _callState == CallState.connected ||
                        _showKeypad)
                      _showKeypad
                          ? _buildKeypad(colors)
                          : _buildControls(colors),
                    SizedBox(height: _showKeypad ? 10 : 24),
                    _buildActionButtons(colors),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallBackground(AppSemanticColors colors, Color accent) {
    final style = themeService.callBgStyle;

    switch (style) {
      case CallBgStyle.gradient:
        return AnimatedBuilder(
          animation: _bgController,
          builder: (_, __) {
            final t = _bgController.value;
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accent.withAlpha(120),
                    HSLColor.fromAHSL(
                      1,
                      (t * 360) % 360,
                      0.6,
                      0.4,
                    ).toColor().withAlpha(100),
                    colors.scaffold,
                  ],
                ),
              ),
            );
          },
        );

      case CallBgStyle.pulse:
        return AnimatedBuilder(
          animation: _bgController,
          builder: (_, __) {
            final t = _bgController.value;
            return Container(
              color: colors.scaffold,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  for (int i = 0; i < 4; i++)
                    Container(
                      width: 100 + ((t + i * 0.25) % 1.0) * 300,
                      height: 100 + ((t + i * 0.25) % 1.0) * 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accent.withAlpha(
                            (120 * (1 - ((t + i * 0.25) % 1.0))).toInt(),
                          ),
                          width: 2,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );

      case CallBgStyle.wave:
        return AnimatedBuilder(
          animation: _bgController,
          builder: (_, __) {
            final t = _bgController.value;
            return Container(
              color: colors.scaffold,
              child: CustomPaint(
                size: Size.infinite,
                painter: _CallWavePainter(
                  t: t,
                  color: accent,
                  bgColor: colors.scaffold,
                ),
              ),
            );
          },
        );

      case CallBgStyle.particles:
        return AnimatedBuilder(
          animation: _bgController,
          builder: (_, __) {
            final t = _bgController.value;
            final w = MediaQuery.of(context).size.width;
            final h = MediaQuery.of(context).size.height;
            return Container(
              color: colors.scaffold,
              child: Stack(
                children: [
                  for (int i = 0; i < 20; i++)
                    Positioned(
                      left:
                          (math.sin(t * 2 * math.pi + i * 0.6) * 0.5 + 0.5) *
                          w *
                          0.9,
                      top:
                          (math.cos(t * 1.5 * math.pi + i * 0.9) * 0.5 + 0.5) *
                              h *
                              0.8 +
                          50,
                      child: Container(
                        width: 4 + (i % 4) * 3,
                        height: 4 + (i % 4) * 3,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withAlpha(120 + (i * 10)),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );

      case CallBgStyle.aurora:
        return AnimatedBuilder(
          animation: _bgController,
          builder: (_, __) {
            final t = _bgController.value;
            return Container(
              decoration: BoxDecoration(
                gradient: SweepGradient(
                  center: const Alignment(0.3, -0.3),
                  transform: GradientRotation(t * math.pi * 2),
                  colors: [
                    accent.withAlpha(100),
                    Colors.purple.withAlpha(80),
                    Colors.teal.withAlpha(70),
                    accent.withAlpha(100),
                  ],
                ),
              ),
            );
          },
        );

      case CallBgStyle.mesh:
        return AnimatedBuilder(
          animation: _bgController,
          builder: (_, __) {
            final t = _bgController.value;
            return Container(
              color: colors.scaffold,
              child: CustomPaint(
                size: Size.infinite,
                painter: _CallMeshPainter(t: t, color: accent),
              ),
            );
          },
        );

      case CallBgStyle.custom:
        final path = themeService.customCallBgPath;
        if (path != null && path.isNotEmpty && File(path).existsSync()) {
          return Image.file(
            File(path),
            key: ValueKey(path),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accent.withAlpha(140),
                    colors.scaffold,
                    colors.scaffold,
                  ],
                ),
              ),
            ),
          );
        }
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [accent.withAlpha(140), colors.scaffold, colors.scaffold],
            ),
          ),
        );
    }
  }

  Widget _buildFrostedOverlay(AppSemanticColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = colors.scaffold;
    return ClipRect(
      child: BackdropFilter(
        // Keep the frosted-glass softness without hiding the selected call
        // background behind an opaque 70% scrim.
        filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                tint.withAlpha(isDark ? 120 : 90),
                tint.withAlpha(isDark ? 24 : 18),
                tint.withAlpha(isDark ? 40 : 30),
                tint.withAlpha(isDark ? 130 : 100),
              ],
              stops: const [0.0, 0.28, 0.68, 1.0],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(Color baseColor, AppSemanticColors colors) {
    final hasPhoto =
        widget.contactPhoto != null && widget.contactPhoto!.isNotEmpty;
    return AnimatedBuilder(
      animation: _pulseController,
      builder:
          (_, __) => Transform.scale(
            scale: 0.9 + _pulseController.value * 0.1,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: baseColor.withAlpha(30),
                border: Border.all(color: baseColor.withAlpha(80), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: baseColor.withAlpha(60),
                    blurRadius: 30,
                    spreadRadius: 10,
                  ),
                ],
                image:
                    hasPhoto
                        ? DecorationImage(
                          image: MemoryImage(widget.contactPhoto!),
                          fit: BoxFit.cover,
                          onError: (_, __) {},
                        )
                        : null,
              ),
              child:
                  hasPhoto
                      ? null
                      : Center(
                        child: Text(
                          widget.name.trim().isEmpty
                              ? '#'
                              : widget.name.trim()[0].toUpperCase(),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 52,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
            ),
          ),
    );
  }

  Widget _buildStatusChip(AppSemanticColors colors) {
    final connected = _callState == CallState.connected;
    final label =
        _isOnHold
            ? 'On hold'
            : connected
            ? _fmt(_callSeconds)
            : _callState == CallState.ringing
            ? 'Incoming Call'
            : 'Calling...';
    final active = connected && !_isOnHold;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: active ? colors.callActive : colors.success.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? colors.textPrimary : colors.success,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildActionButtons(AppSemanticColors colors) {
    if (widget.isIncoming && _callState == CallState.ringing) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            Expanded(
              child: _SlideCallAction(
                key: const ValueKey('answer-slider'),
                label: 'Answer',
                icon: Icons.call_rounded,
                color: colors.success,
                iconColor: colors.textPrimary,
                direction: 1,
                onConfirm: _answerCall,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _SlideCallAction(
                key: const ValueKey('decline-slider'),
                label: 'Decline',
                icon: Icons.call_end_rounded,
                color: colors.destructive,
                iconColor: colors.textPrimary,
                direction: -1,
                onConfirm: _rejectCall,
              ),
            ),
          ],
        ),
      );
    }
    return GestureDetector(
      onTap: _endCall,
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: colors.destructive,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: colors.destructive.withAlpha(80),
              blurRadius: 20,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Icon(Icons.call_end, color: colors.textPrimary, size: 32),
      ),
    );
  }

  Widget _buildControls(AppSemanticColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        decoration: BoxDecoration(
          color: colors.callInactive,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: colors.divider),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _actionBtn(
              _isMuted ? Icons.mic_off : Icons.mic,
              'Mute',
              _isMuted,
              _toggleMute,
              colors,
            ),
            _actionBtn(
              Icons.grid_view_rounded,
              'Keypad',
              false,
              _toggleKeypad,
              colors,
            ),
            _actionBtn(
              _isSpeaker ? Icons.volume_up : Icons.volume_down,
              'Speaker',
              _isSpeaker,
              _toggleSpeaker,
              colors,
            ),
            _actionBtn(
              _isOnHold ? Icons.play_arrow : Icons.pause,
              _isOnHold ? 'Resume' : 'Hold',
              _isOnHold,
              _toggleHold,
              colors,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleMute() async {
    final next = !_isMuted;
    final ok = await callService.setMuted(next);
    if (!mounted) return;
    if (ok) setState(() => _isMuted = next);
  }

  Future<void> _toggleSpeaker() async {
    final next = !_isSpeaker;
    final ok = await callService.setSpeaker(next);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Audio route unavailable')),
      );
    }
  }

  Future<void> _toggleHold() async {
    final ok = await callService.setHold(!_isOnHold);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hold is unavailable for this call')),
      );
    }
  }

  Widget _buildKeypad(AppSemanticColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            mainAxisSpacing: 8,
            crossAxisSpacing: 16,
            childAspectRatio: 1.5,
            physics: const NeverScrollableScrollPhysics(),
            children:
                [
                  '1',
                  '2',
                  '3',
                  '4',
                  '5',
                  '6',
                  '7',
                  '8',
                  '9',
                  '*',
                  '0',
                  '#',
                ].map((d) => _dtmfBtn(d, colors)).toList(),
          ),
          TextButton(
            onPressed: _toggleKeypad,
            child: Text(
              'Hide',
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dtmfBtn(String d, AppSemanticColors colors) {
    return GestureDetector(
      onTap: () => _addDTMF(d),
      child: Container(
        decoration: BoxDecoration(
          color: colors.inputFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.inputBorder),
        ),
        child: Center(
          child: Text(
            d,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionBtn(
    IconData icon,
    String label,
    bool active,
    VoidCallback onTap,
    AppSemanticColors colors,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: active ? colors.callActive : colors.callInactive,
              shape: BoxShape.circle,
              border: Border.all(color: colors.divider),
            ),
            child: Icon(icon, color: colors.textPrimary, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(color: colors.textSecondary, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _SlideCallAction extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color iconColor;
  final int direction;
  final Future<bool> Function() onConfirm;

  const _SlideCallAction({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.direction,
    required this.onConfirm,
  });

  @override
  State<_SlideCallAction> createState() => _SlideCallActionState();
}

class _SlideCallActionState extends State<_SlideCallAction>
    with SingleTickerProviderStateMixin {
  static const double _knobSize = 56;
  static const double _trackHeight = 70;
  static const double _padding = 7;
  static const double _confirmThreshold = 0.78;

  late final AnimationController _snapController;
  double _progress = 0;
  double _travel = 1;
  bool _busy = false;
  bool _dragging = false;
  Timer? _resetGuard;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
      if (!mounted) return;
      setState(
        () => _progress = _snapController.value.clamp(0.0, 1.0),
      );
    });
  }

  @override
  void dispose() {
    _resetGuard?.cancel();
    _snapController.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (!mounted) return;
    _snapController.stop();
    _snapController.value = _progress.clamp(0.0, 1.0);
    _snapController.animateTo(
      target.clamp(0.0, 1.0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _complete() async {
    if (_busy || !mounted) return;
    _resetGuard?.cancel();
    _snapController.stop();
    setState(() {
      _busy = true;
      _dragging = false;
      _progress = 1;
    });
    HapticFeedback.mediumImpact();
    bool ok = false;
    try {
      ok = await widget.onConfirm();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (ok) {
      // Hold the completed position while Telecom delivers the new state.
      // If nothing changes (for example an OEM rejected the action), allow
      // the user to try again instead of leaving the control stuck.
      _resetGuard = Timer(const Duration(seconds: 3), () {
        if (!mounted || !_busy) return;
        _snapController.value = 0;
        setState(() {
          _busy = false;
          _progress = 0;
        });
      });
    } else {
      setState(() => _busy = false);
      _animateTo(0);
    }
  }

  void _onDragStart(DragStartDetails details) {
    if (_busy) return;
    _resetGuard?.cancel();
    _snapController.stop();
    setState(() => _dragging = true);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_busy || !_dragging) return;
    final delta = details.primaryDelta ?? details.delta.dx;
    if (_travel <= 0 || delta == 0) return;
    final next = (_progress + delta * widget.direction / _travel).clamp(
      0.0,
      1.0,
    );
    if (next == _progress) return;
    final oldStep = (_progress * 5).floor();
    final newStep = (next * 5).floor();
    if (newStep != oldStep) HapticFeedback.selectionClick();
    setState(() => _progress = next);
  }

  void _onDragEnd(DragEndDetails details) {
    if (_busy) return;
    setState(() => _dragging = false);
    if (_progress >= _confirmThreshold) {
      _complete();
    } else {
      _animateTo(0);
    }
  }

  void _onDragCancel() {
    if (_busy) return;
    setState(() => _dragging = false);
    _animateTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).colorScheme.onSurface;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        _travel = math.max(0.0, width - _knobSize - _padding * 2);
        final knobLeft =
            _padding +
            (widget.direction > 0 ? _progress : 1 - _progress) * _travel;
        final textOpacity = (1 - _progress * 0.85).clamp(0.15, 1.0);
        return Semantics(
          button: true,
          label: 'Slide to ${widget.label.toLowerCase()}',
          onTap: _busy ? null : _complete,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: _onDragStart,
            onHorizontalDragUpdate: _onDragUpdate,
            onHorizontalDragEnd: _onDragEnd,
            onHorizontalDragCancel: _onDragCancel,
            child: SizedBox(
              height: _trackHeight,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.color.withAlpha(isDark ? 55 : 38),
                        borderRadius: BorderRadius.circular(_trackHeight / 2),
                        border: Border.all(
                          color: widget.color.withAlpha(isDark ? 150 : 120),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(
                      left: widget.direction < 0 ? _knobSize + 2 : 12,
                      right: widget.direction > 0 ? _knobSize + 2 : 12,
                    ),
                    child: Opacity(
                      opacity: textOpacity,
                      child: Row(
                        mainAxisAlignment:
                            widget.direction > 0
                                ? MainAxisAlignment.end
                                : MainAxisAlignment.start,
                        mainAxisSize: MainAxisSize.max,
                        children: [
                          if (widget.direction < 0)
                            Icon(
                              Icons.chevron_left_rounded,
                              color: widget.color,
                              size: 20,
                            ),
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (widget.direction > 0)
                            Icon(
                              Icons.chevron_right_rounded,
                              color: widget.color,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: knobLeft,
                    top: (_trackHeight - _knobSize) / 2,
                    child: Container(
                      width: _knobSize,
                      height: _knobSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.color,
                        boxShadow: [
                          BoxShadow(
                            color: widget.color.withAlpha(90),
                            blurRadius: 14,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Icon(widget.icon, color: widget.iconColor, size: 27),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CallWavePainter extends CustomPainter {
  final double t;
  final Color color;
  final Color bgColor;
  _CallWavePainter({
    required this.t,
    required this.color,
    required this.bgColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke;
    for (int i = 0; i < 5; i++) {
      final path = Path();
      paint.color = color.withAlpha(100 - i * 15);
      for (double x = 0; x <= size.width; x += 2) {
        final y =
            size.height * 0.5 +
            math.sin(
                  (x / size.width) * math.pi * 6 + t * math.pi * 2 + i * 1.0,
                ) *
                (30 - i * 5);
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CallWavePainter old) => old.t != t;
}

class _CallMeshPainter extends CustomPainter {
  final double t;
  final Color color;
  _CallMeshPainter({required this.t, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..strokeWidth = 1;
    final cols = 6;
    final rows = 8;
    for (int i = 0; i <= cols; i++) {
      for (int j = 0; j <= rows; j++) {
        final x =
            (i / cols) * size.width +
            math.sin(t * math.pi * 2 + i + j * 0.5) * 15;
        final y =
            (j / rows) * size.height * 0.6 +
            size.height * 0.2 +
            math.cos(t * math.pi * 2 + i * 0.5 + j) * 15;
        paint.color = color.withAlpha(
          80 + (math.sin(t * math.pi * 2 + i + j) * 60).toInt().abs(),
        );
        canvas.drawCircle(Offset(x, y), 2.5, paint);
        if (i < cols) {
          final x2 =
              ((i + 1) / cols) * size.width +
              math.sin(t * math.pi * 2 + (i + 1) + j * 0.5) * 15;
          final y2 =
              (j / rows) * size.height * 0.6 +
              size.height * 0.2 +
              math.cos(t * math.pi * 2 + (i + 1) * 0.5 + j) * 15;
          paint.color = color.withAlpha(40);
          canvas.drawLine(Offset(x, y), Offset(x2, y2), paint);
        }
        if (j < rows) {
          final x2 =
              (i / cols) * size.width +
              math.sin(t * math.pi * 2 + i + (j + 1) * 0.5) * 15;
          final y2 =
              ((j + 1) / rows) * size.height * 0.6 +
              size.height * 0.2 +
              math.cos(t * math.pi * 2 + i * 0.5 + (j + 1)) * 15;
          paint.color = color.withAlpha(40);
          canvas.drawLine(Offset(x, y), Offset(x2, y2), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CallMeshPainter old) => old.t != t;
}
