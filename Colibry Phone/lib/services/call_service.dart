import 'dart:async';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum NativeCallState {
  idle,
  dialing,
  ringing,
  active,
  disconnected,
  connecting,
  holding,
}

class IncomingCallInfo {
  final String number;
  final String name;

  IncomingCallInfo({required this.number, required this.name});
}

/// Data about an active call to show in the overlay.
class CallOverlayData {
  final String number;
  final String name;
  final bool isIncoming;
  final Uint8List? contactPhoto;
  final VoidCallback? onDismiss;
  final Duration? initialDuration;

  const CallOverlayData({
    required this.number,
    required this.name,
    this.isIncoming = false,
    this.contactPhoto,
    this.onDismiss,
    this.initialDuration,
  });
}

class CallService {
  static const MethodChannel _callChannel = MethodChannel(
    'com.colibry.phone/calls',
  );
  static const EventChannel _callEvents = EventChannel(
    'com.colibry.phone/call_events',
  );

  static final CallService _instance = CallService._internal();
  factory CallService() => _instance;
  CallService._internal();

  final StreamController<IncomingCallInfo> _incomingCallController =
      StreamController<IncomingCallInfo>.broadcast();
  final StreamController<IncomingCallInfo> _outgoingCallController =
      StreamController<IncomingCallInfo>.broadcast();
  final StreamController<NativeCallState> _callStateController =
      StreamController<NativeCallState>.broadcast();
  final StreamController<CallOverlayData> _callOverlayController =
      StreamController<CallOverlayData>.broadcast();
  final StreamController<Map<String, dynamic>> _postCallController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<IncomingCallInfo> get onIncomingCall => _incomingCallController.stream;
  Stream<IncomingCallInfo> get onOutgoingCall => _outgoingCallController.stream;
  Stream<NativeCallState> get onCallStateChanged => _callStateController.stream;
  final _speakerChanges = StreamController<bool>.broadcast();
  Stream<bool> get onSpeakerChanged => _speakerChanges.stream;
  bool speakerActive = false;
  Stream<CallOverlayData> get onCallOverlay => _callOverlayController.stream;
  Stream<Map<String, dynamic>> get onPostCall => _postCallController.stream;

  CallOverlayData? _lastCallOverlay;
  CallOverlayData? get lastCallOverlay => _lastCallOverlay;
  DateTime? _callStartTime;
  String? _nativeCallId;
  DateTime? get connectedAt => _callStartTime;
  Duration? _lastCompletedDuration;
  Duration? get lastCompletedDuration => _lastCompletedDuration;

  void showCallOverlay({
    required String number,
    required String name,
    bool isIncoming = false,
    Uint8List? contactPhoto,
  }) {
    final existing = _lastCallOverlay;
    if (existing != null &&
        existing.number == number &&
        existing.name == name &&
        existing.isIncoming == isIncoming &&
        listEquals(existing.contactPhoto, contactPhoto) &&
        _currentState != NativeCallState.disconnected &&
        _currentState != NativeCallState.idle) {
      return;
    }
    final data = CallOverlayData(
      number: number,
      name: name,
      isIncoming: isIncoming,
      contactPhoto: contactPhoto,
    );
    _lastCallOverlay = data;
    _lastCompletedDuration = null;
    _callOverlayController.add(data);
  }

  NativeCallState _currentState = NativeCallState.idle;
  NativeCallState get currentState => _currentState;

  StreamSubscription? _eventSubscription;
  bool _isInitialized = false;

  String? _lastIncomingNumber;
  DateTime? _lastIncomingTime;

  void initialize() {
    if (_isInitialized) return;
    _isInitialized = true;

    // Check for pending calls that happened before this Flutter instance was ready
    _checkPendingCall();

    // Listen for method channel calls FROM native
    _callChannel.setMethodCallHandler((call) async {
      if (call.method == 'incomingCall') {
        final args = call.arguments as Map<dynamic, dynamic>;
        final number = args['number'] as String? ?? 'Unknown';
        final name = args['name'] as String? ?? '';
        final photo = args['photo'] is Uint8List ? args['photo'] as Uint8List : null;
        _handleIncomingCallData(number, name);
        showCallOverlay(
          number: number,
          name: name,
          isIncoming: true,
          contactPhoto: photo,
        );
      }
      if (call.method == 'outgoingCall') {
        final args = call.arguments as Map<dynamic, dynamic>;
        final number = args['number'] as String? ?? 'Unknown';
        final name = args['name'] as String? ?? '';
        final photo = args['photo'] is Uint8List ? args['photo'] as Uint8List : null;
        _handleOutgoingCallData(number, name);
        showCallOverlay(
          number: number,
          name: name,
          isIncoming: false,
          contactPhoto: photo,
        );
      }
      return null;
    });

    // Listen for event channel stream
    _eventSubscription = _callEvents.receiveBroadcastStream().listen(
      (event) {
        if (event is Map) {
          final eventType = event['event'] as String?;
          final speaker = event['speaker'];
          if (speaker is bool && speakerActive != speaker) {
            speakerActive = speaker;
            _speakerChanges.add(speaker);
          }
          final state = event['state'] as String?;

          // Process state first so incoming/outgoing handlers see the latest state
          if (state != null) {
            final oldState = _currentState;
            final nextState = _parseState(state);
            final callId = event['callId'] as String?;
            final connected = event['connectedAt'] as int?;
            if (callId != null && callId != _nativeCallId) {
              _nativeCallId = callId;
              _callStartTime = null;
            }
            if (connected != null && connected > 0) {
              _callStartTime = DateTime.fromMillisecondsSinceEpoch(connected);
            }
            _currentState = nextState;
            // Reattached engines can receive the same Telecom state again.
            if (nextState != oldState) {
              _callStateController.add(_currentState);
            }

            if (_currentState == NativeCallState.active &&
                oldState != NativeCallState.active) {
              _callStartTime ??= DateTime.now();
            }

            // Clear tracking when call ends
            if ((_currentState == NativeCallState.disconnected ||
                    _currentState == NativeCallState.idle) &&
                _lastCompletedDuration == null) {
              if (_lastCallOverlay != null) {
                final duration =
                    _callStartTime != null
                        ? DateTime.now().difference(_callStartTime!)
                        : Duration.zero;
                _lastCompletedDuration = duration;
                _postCallController.add({
                  'number': _lastCallOverlay!.number,
                  'name': _lastCallOverlay!.name,
                  'duration': duration.inSeconds,
                  'isIncoming': _lastCallOverlay!.isIncoming,
                  'wasAnswered':
                      oldState == NativeCallState.active ||
                      oldState == NativeCallState.holding,
                });
              }
              _lastIncomingNumber = null;
              _lastCallOverlay = null;
              _callStartTime = null;
            }

            debugPrint('CallService: State changed to $_currentState');
          }

          if (eventType == 'incoming') {
            // Guard: don't process incoming if we're already in a terminal state
            if (_currentState == NativeCallState.disconnected ||
                _currentState == NativeCallState.idle) {
              debugPrint(
                'CallService: Ignoring stale incoming event (state=$_currentState)',
              );
              return;
            }
            final number = event['number'] as String? ?? 'Unknown';
            final name = event['name'] as String? ?? '';
            final photo = event['photo'] is Uint8List ? event['photo'] as Uint8List : null;
            _handleIncomingCallData(number, name);
            showCallOverlay(
              number: number,
              name: name,
              isIncoming: true,
              contactPhoto: photo,
            );
          }
          if (eventType == 'outgoing') {
            if (_currentState == NativeCallState.disconnected ||
                _currentState == NativeCallState.idle) {
              debugPrint(
                'CallService: Ignoring stale outgoing event (state=$_currentState)',
              );
              return;
            }
            final number = event['number'] as String? ?? 'Unknown';
            final name = event['name'] as String? ?? '';
            final photo = event['photo'] is Uint8List ? event['photo'] as Uint8List : null;
            _handleOutgoingCallData(number, name);
            showCallOverlay(
              number: number,
              name: name,
              isIncoming: false,
              contactPhoto: photo,
            );
          }
        }
      },
      onError: (error) {
        debugPrint('CallService: Event stream error: $error');
      },
    );

    debugPrint('CallService: Initialized');
  }

  Future<void> _checkPendingCall() async {
    try {
      final pending = await _callChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getPendingCall',
      );
      if (pending != null) {
        final isIncoming = pending['type'] == 'incoming';
        final number = pending['number'] as String? ?? 'Unknown';
        final name = pending['name'] as String? ?? '';
        final photo = pending['photo'] is Uint8List ? pending['photo'] as Uint8List : null;
        showCallOverlay(
          number: number,
          name: name,
          isIncoming: isIncoming,
          contactPhoto: photo,
        );
      }
    } catch (e) {
      debugPrint('CallService: Error checking pending call: $e');
    }
  }

  void _handleIncomingCallData(String number, String name) {
    // Deduplicate: If same number within 2 seconds, ignore
    final now = DateTime.now();
    if (_lastIncomingNumber == number &&
        _lastIncomingTime != null &&
        now.difference(_lastIncomingTime!).inSeconds < 2) {
      debugPrint(
        'CallService: Ignoring duplicate incoming call event for $number',
      );
      return;
    }

    _lastIncomingNumber = number;
    _lastIncomingTime = now;

    final info = IncomingCallInfo(number: number, name: name);
    _incomingCallController.add(info);
    debugPrint('CallService: Notifying of incoming call from $number');
  }

  void _handleOutgoingCallData(String number, String name) {
    final info = IncomingCallInfo(number: number, name: name);
    _outgoingCallController.add(info);
    debugPrint('CallService: Notifying of outgoing call to $number');
  }

  NativeCallState _parseState(String state) {
    switch (state) {
      case 'dialing':
        return NativeCallState.dialing;
      case 'ringing':
        return NativeCallState.ringing;
      case 'active':
        return NativeCallState.active;
      case 'disconnected':
        return NativeCallState.disconnected;
      case 'connecting':
      case 'selectAccount':
      case 'disconnecting':
        return NativeCallState.connecting;
      case 'holding':
        return NativeCallState.holding;
      default:
        return NativeCallState.idle;
    }
  }

  Future<bool> answerCall() async {
    try {
      final result = await _callChannel.invokeMethod<bool>('answerCall');
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error answering call: $e');
      return false;
    }
  }

  Future<bool> rejectCall() async {
    try {
      final result = await _callChannel.invokeMethod<bool>('rejectCall');
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error rejecting call: $e');
      return false;
    }
  }

  Future<bool> endCall() async {
    try {
      final result = await _callChannel.invokeMethod<bool>('endCall');
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error ending call: $e');
      return false;
    }
  }

  Future<bool> makeCall(String number) async {
    try {
      final result = await _callChannel.invokeMethod<bool>('makeCall', {
        'number': number,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error making call: $e');
      return false;
    }
  }

  Future<bool> sendDtmf(String digit) async {
    try {
      final result = await _callChannel.invokeMethod<bool>('sendDtmf', {
        'digit': digit,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error sending DTMF: $e');
      return false;
    }
  }

  Future<bool> hasActiveCall() async {
    try {
      final result = await _callChannel.invokeMethod<bool>('hasActiveCall');
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error checking active call: $e');
      return false;
    }
  }

  Future<bool> setMuted(bool muted) async {
    try {
      final result = await _callChannel.invokeMethod<bool>('setMuted', {
        'muted': muted,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error setting mute: $e');
      return false;
    }
  }

  Future<bool> setSpeaker(bool speaker) async {
    try {
      final result = await _callChannel.invokeMethod<bool>('setSpeaker', {
        'speaker': speaker,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error setting speaker: $e');
      return false;
    }
  }

  Future<bool> setHold(bool hold) async {
    try {
      final result = await _callChannel.invokeMethod<bool>('setHold', {
        'hold': hold,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error setting hold: $e');
      return false;
    }
  }

  /// Tell native to finish activity if we were on lock screen
  Future<void> finishIfLocked() async {
    try {
      await _callChannel.invokeMethod('finishIfLocked');
    } catch (e) {
      debugPrint('CallService: Error calling finishIfLocked: $e');
    }
  }

  // MANAGE_OWN_CALLS permission (handled via DIALER channel in native)
  Future<bool> hasManageOwnCalls() async {
    try {
      final result = await _callChannel.invokeMethod<bool>('hasManageOwnCalls');
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error checking manage own calls: $e');
      return false;
    }
  }

  Future<bool> launchCallActivity({
    required String number,
    required String name,
    bool incoming = false,
  }) async {
    try {
      final result = await _callChannel.invokeMethod<bool>(
        'launchCallActivity',
        {'number': number, 'name': name, 'incoming': incoming},
      );
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error launching call activity: $e');
      return false;
    }
  }

  Future<bool> finishActivity() async {
    try {
      _lastCallOverlay = null;
      final result = await _callChannel.invokeMethod<bool>('finishActivity');
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error finishing activity: $e');
      return false;
    }
  }

  Future<bool> moveTaskToBack() async {
    try {
      final result = await _callChannel.invokeMethod<bool>('moveTaskToBack');
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error moving task to back: $e');
      return false;
    }
  }

  Future<bool> setQuietRingOnPickup(bool enabled) async {
    try {
      final result = await _callChannel.invokeMethod<bool>(
        'setQuietRingOnPickup',
        {'enabled': enabled},
      );
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error setting quiet ring on pickup: $e');
      return false;
    }
  }

  Future<bool> setPocketMode(bool enabled) async {
    try {
      final result = await _callChannel.invokeMethod<bool>('setPocketMode', {
        'enabled': enabled,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error setting pocket mode: $e');
      return false;
    }
  }

  Future<bool> setFlipForSpeaker(bool enabled) async {
    try {
      final result = await _callChannel.invokeMethod<bool>(
        'setFlipForSpeaker',
        {'enabled': enabled},
      );
      return result ?? false;
    } catch (e) {
      debugPrint('CallService: Error setting flip for speaker: $e');
      return false;
    }
  }

  void dispose() {
    _eventSubscription?.cancel();
    _incomingCallController.close();
    _outgoingCallController.close();
    _callStateController.close();
    _speakerChanges.close();
    _callOverlayController.close();
    _postCallController.close();
  }
}

// Global instance
final callService = CallService();
