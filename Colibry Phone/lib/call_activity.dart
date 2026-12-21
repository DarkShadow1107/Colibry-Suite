import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'screens/call_screen.dart';
import 'screens/call_end_screen.dart';
import 'services/call_service.dart';
import 'services/phone_utils.dart';

/// Full-screen overlay that shows call screens (CallScreen, CallEndScreen).
/// This sits on top of the main app UI when a call is active.
/// It has its own internal navigation (CallScreen -> CallEndScreen).
/// It intercepts back button — minimizes to background during active call.
/// It self-terminates when the call ends.
class CallOverlay extends StatefulWidget {
  final CallOverlayData data;

  const CallOverlay({super.key, required this.data});

  @override
  State<CallOverlay> createState() => _CallOverlayState();
}

class _CallOverlayState extends State<CallOverlay> {
  late String _number;
  late String _name;
  late bool _isIncoming;
  Uint8List? _photo;
  bool _callEnded = false;
  Duration _callDuration = Duration.zero;
  CallOverlayPhase _phase = CallOverlayPhase.callScreen;
  StreamSubscription? _callStateSub;

  @override
  void initState() {
    super.initState();
    _number = widget.data.number;
    _name = widget.data.name;
    _isIncoming = widget.data.isIncoming;
    _photo = widget.data.contactPhoto;
    _callDuration = widget.data.initialDuration ?? Duration.zero;

    _callStateSub = callService.onCallStateChanged.listen(_onNativeCallState);
  }

  @override
  void dispose() {
    _callStateSub?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CallOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.data;
    if (next.number == _number &&
        next.name == _name &&
        next.isIncoming == _isIncoming &&
        identical(next.contactPhoto, _photo)) {
      return;
    }
    final differentCall =
        next.number != _number || next.isIncoming != _isIncoming;
    setState(() {
      _number = next.number;
      _name = next.name;
      _isIncoming = next.isIncoming;
      _photo = next.contactPhoto;
      if (differentCall) {
        _callEnded = false;
        _callDuration = next.initialDuration ?? Duration.zero;
        _phase = CallOverlayPhase.callScreen;
      }
    });
  }

  void _onNativeCallState(NativeCallState state) {
    if (!mounted) return;
    if (state == NativeCallState.disconnected ||
        state == NativeCallState.idle) {
      if (!_callEnded) {
        _onCallEnded(callService.lastCompletedDuration ?? _callDuration);
      }
    }
  }

  void _onCallEnded(Duration duration) {
    if (!mounted || _callEnded) return;
    _callEnded = true;
    _callDuration = duration;
    _showCallEndScreen();
  }

  void _showCallEndScreen() {
    if (!mounted) return;
    setState(() => _phase = CallOverlayPhase.callEndScreen);
  }

  void _dismiss() {
    widget.data.onDismiss?.call();
  }

  /// Handle system back during call: minimize to background
  Future<bool> _onWillPop() async {
    if (_phase == CallOverlayPhase.callEndScreen) {
      _dismiss();
      return false;
    }
    if (_callEnded) {
      _dismiss();
      return false;
    }
    await callService.moveTaskToBack();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onWillPop();
      },
      child: _buildContentSafe(),
    );
  }

  Widget _buildContentSafe() {
    try {
      return _buildContent();
    } catch (e) {
      debugPrint('CallOverlay: build error: $e');
      return _buildErrorFallback();
    }
  }

  Widget _buildErrorFallback() {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 64),
              const SizedBox(height: 16),
              Text(
                '$_name ($_number)',
                style: const TextStyle(color: Colors.white, fontSize: 20),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _dismiss,
                icon: const Icon(Icons.close),
                label: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_phase == CallOverlayPhase.callEndScreen) {
      return CallEndScreen(
        name: _name,
        number: _number,
        callDuration: _callDuration,
        onDismiss: _dismiss,
        onCallBack: () async {
          final clean = _number.replaceAll(RegExp(r'[^0-9+]'), '');
          if (clean.isEmpty) return;
          await PhoneUtils.makeCall(clean);
        },
      );
    }

    return CallScreen(
      name: _name,
      number: _number,
      contactPhoto: _photo,
      isIncoming: _isIncoming,
      onCallEnded: _onCallEnded,
    );
  }
}

enum CallOverlayPhase { callScreen, callEndScreen }
