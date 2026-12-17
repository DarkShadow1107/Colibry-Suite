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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final nativeState = callService.currentState;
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
    _callTimer?.cancel();
    _pulseController.dispose();
    _bgController.dispose();
    super.dispose();
  }

  Future<void> _answerCall() async {
    if (_requestingCallAction) return;
    _requestingCallAction = true;
    final answered = await callService.answerCall();
    _requestingCallAction = false;
    if (!mounted) return;
    if (!answered) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The call could not be answered')),
      );
    }
  }

  Future<void> _rejectCall() async {
    if (_requestingCallAction) return;
    _requestingCallAction = true;
    await callService.rejectCall();
    _requestingCallAction = false;
  }

  Future<void> _endCall() async {
    if (_isEnding || _requestingCallAction) return;
    _requestingCallAction = true;
    final ended = await callService.endCall();
    _requestingCallAction = false;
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
        if (path != null && File(path).existsSync()) {
          return Image.file(
            File(path),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          );
        }
        return Container(color: colors.scaffold);
    }
  }

  Widget _buildFrostedOverlay(AppSemanticColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xB3151518) : const Color(0xB3F5F5F7),
            border: Border(
              top: BorderSide(
                color:
                    isDark ? const Color(0x25FFFFFF) : const Color(0x35FFFFFF),
                width: 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(Color baseColor, AppSemanticColors colors) {
    final hasPhoto = widget.contactPhoto != null;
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
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          GestureDetector(
            onTap: _rejectCall,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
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
                  child: Icon(
                    Icons.call_end,
                    color: colors.textPrimary,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Decline',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _answerCall,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _pulseController,
                  builder:
                      (_, __) => Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: colors.success,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: colors.success.withAlpha(
                                (60 + _pulseController.value * 40).toInt(),
                              ),
                              blurRadius: 20 + _pulseController.value * 15,
                              spreadRadius: 5 + _pulseController.value * 5,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.call,
                          color: colors.textPrimary,
                          size: 32,
                        ),
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Answer',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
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
    if (ok) setState(() => _isSpeaker = next);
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
