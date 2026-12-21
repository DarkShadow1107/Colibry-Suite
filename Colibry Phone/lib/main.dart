import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'call_activity.dart';
import 'screens/home_screen.dart';
import 'services/call_service.dart';
import 'services/data_cache.dart';
import 'services/navigation_service.dart';
import 'services/settings_service.dart';
import 'services/theme_service.dart';
import 'services/permission_helper.dart';

/// Public method to refresh call logs from anywhere
Future<void> refreshCallLogs() async {
  try {
    await dataCache.refreshCallLogs();
  } catch (_) {}
}

void main() async {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Initialize services — each is guarded so one failure doesn't block the app
      try {
        await settingsService.initialize();
      } catch (e) {
        debugPrint('main: settingsService.initialize failed: $e');
      }
      try {
        await themeService.initialize();
      } catch (e) {
        debugPrint('main: themeService.initialize failed: $e');
      }
      try {
        callService.initialize();
      } catch (e) {
        debugPrint('main: callService.initialize failed: $e');
      }

      try {
        final modes = await FlutterDisplayMode.supported;
        if (modes.isNotEmpty) {
          final h = modes.reduce(
            (a, b) => a.refreshRate > b.refreshRate ? a : b,
          );
          await FlutterDisplayMode.setPreferredMode(h);
        }
      } catch (_) {}

      try {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } catch (e) {
        debugPrint('main: SystemChrome setup failed: $e');
      }

      runApp(const PhoneApp());
    },
    (error, stack) {
      debugPrint('main: Uncaught error: $error\n$stack');
    },
  );
}

class PhoneApp extends StatefulWidget {
  const PhoneApp({super.key});

  @override
  State<PhoneApp> createState() => _PhoneAppState();
}

class _PhoneAppState extends State<PhoneApp> with WidgetsBindingObserver {
  static const _platform = MethodChannel('com.colibry.phone/dialer');
  StreamSubscription? _callStateSub;
  StreamSubscription? _callOverlaySub;
  bool _hasCheckedPending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeApp();

    // After the first frame, check if a call arrived while we were starting up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingCallRoute();
    });
  }

  Future<void> _initializeApp() async {
    // Listen before permission UI can pause this activity. An incoming call
    // must not be missed while the user is deciding on a permission prompt.
    try {
      _callStateSub = callService.onCallStateChanged.listen(
        _onNativeCallStateChanged,
      );
    } catch (_) {}
    try {
      _callOverlaySub = callService.onCallOverlay.listen(_onCallOverlay);
    } catch (_) {}
    await _requestPermissions();
    if (!mounted) return;
    _syncRingtoneToNative();
  }

  Future<void> _requestPermissions() async {
    final hasOverlay = await PermissionHelper.hasOverlayPermission();
    if (!hasOverlay) {
      await PermissionHelper.requestOverlayPermission();
    }
    final hasNotif = await PermissionHelper.hasNotificationPermission();
    final promptShown = settingsService.getNotificationPromptShown();
    if (!hasNotif && !promptShown) {
      await _showNotificationPrompt();
      await settingsService.setNotificationPromptShown(true);
    } else if (!hasNotif) {
      await PermissionHelper.requestNotificationPermission();
    }
  }

  Future<void> _showNotificationPrompt() async {
    if (!mounted) return;
    final shouldRequest = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.notifications_active,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                const Text('Enable Notifications'),
              ],
            ),
            content: const Text(
              'To ensure you never miss an incoming call, please enable notifications. '
              'This allows the app to show call alerts even when the app is in the background.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Not Now'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Enable'),
              ),
            ],
          ),
    );

    if (shouldRequest == true && mounted) {
      await PermissionHelper.requestNotificationPermission();
    }
  }

  @override
  void dispose() {
    _callStateSub?.cancel();
    _callOverlaySub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onNativeCallStateChanged(NativeCallState state) {
    if (!mounted) return;
    if (state == NativeCallState.disconnected ||
        state == NativeCallState.idle) {
      dataCache.refreshCallLogs();
    }
  }

  void _checkPendingCallRoute() {
    if (_hasCheckedPending) return;
    _hasCheckedPending = true;

    try {
      final data = callService.lastCallOverlay;
      if (data != null &&
          callService.currentState != NativeCallState.idle &&
          callService.currentState != NativeCallState.disconnected) {
        _onCallOverlay(data);
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      try {
        dataCache.refreshCallLogs();
      } catch (_) {}
    }
  }

  void _onCallOverlay(CallOverlayData data) {
    if (!mounted) return;
    final current = callService.currentState;
    // Allow overlay launch for ringing/dialing/connecting/active/holding states
    final canLaunch =
        current == NativeCallState.ringing ||
        current == NativeCallState.dialing ||
        current == NativeCallState.connecting ||
        current == NativeCallState.active ||
        current == NativeCallState.holding;
    if (!canLaunch) {
      debugPrint(
        'main.dart: Ignoring call overlay launch as call state is $current',
      );
      return;
    }
    // Dispatch to the next frame so the Navigator is guaranteed to be mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cs = callService.currentState;
      final stillCanLaunch =
          cs == NativeCallState.ringing ||
          cs == NativeCallState.dialing ||
          cs == NativeCallState.connecting ||
          cs == NativeCallState.active ||
          cs == NativeCallState.holding;
      if (!stillCanLaunch || callService.lastCallOverlay == null) {
        return;
      }
      try {
        showCallScreenRoute(
          number: data.number,
          name: data.name,
          isIncoming: data.isIncoming,
        );
      } catch (_) {}
    });
  }

  Future<void> _syncRingtoneToNative() async {
    try {
      final uri = settingsService.getRingtoneUri();
      await _platform.invokeMethod('setCustomRingtoneUri', {'uri': uri ?? ''});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeService,
      builder: (_, __) {
        final t = themeService.currentTheme;
        final isDark =
            themeService.themeMode == ThemeMode.dark ||
            (themeService.themeMode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value:
              isDark
                  ? SystemUiOverlayStyle.light.copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                  )
                  : SystemUiOverlayStyle.dark.copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                  ),
          child: MaterialApp(
            navigatorKey: navigatorKey,
            title: 'Phone',
            debugShowCheckedModeBanner: false,
            theme: t.light,
            darkTheme: t.dark,
            themeMode: themeService.themeMode,
            builder: _buildAppWrapper,
            home: const HomeScreen(),
          ),
        );
      },
    );
  }

  Widget _buildAppWrapper(BuildContext context, Widget? child) {
    if (child == null) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Container(
        color: isDark ? const Color(0xFF121214) : const Color(0xFFF2F2F7),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content = child;

    if (themeService.isFrostedGlass) {
      content = Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors:
                    isDark
                        ? [
                          themeService.accentColor.withAlpha(100),
                          themeService.accentColor.withAlpha(55),
                          const Color(0xFF05080C),
                        ]
                        : [
                          themeService.accentColor.withAlpha(55),
                          themeService.accentColor.withAlpha(22),
                          const Color(0xFFE8ECF0),
                        ],
              ),
            ),
          ),
          ClipRect(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Container(
                decoration: BoxDecoration(
                  color:
                      isDark
                          ? const Color(0xB30A0E14)
                          : const Color(0xB3F2F2F7),
                  border: Border(
                    top: BorderSide(
                      color:
                          isDark
                              ? const Color(0x30FFFFFF)
                              : const Color(0x40FFFFFF),
                      width: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      );
    }

    return Container(
      color: isDark ? const Color(0xFF121214) : const Color(0xFFF2F2F7),
      child: content,
    );
  }
}

final GlobalKey<NavigatorState> callNavigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
void callEntrypoint() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The call wrapper listens for theme changes. Never hold the first call
  // frame behind a cold read of shared preferences.
  unawaited(
    themeService.initialize().catchError((Object e) {
      debugPrint('callEntrypoint: themeService.initialize failed: $e');
    }),
  );
  try {
    callService.initialize();
  } catch (e) {
    debugPrint('callEntrypoint: callService.initialize failed: $e');
  }

  const intentChannel = MethodChannel('com.colibry.phone/call_intent');
  Map<dynamic, dynamic>? intentData;
  try {
    intentData = await intentChannel.invokeMethod<Map<dynamic, dynamic>>(
      'getCallIntent',
    );
  } catch (e) {
    debugPrint('callEntrypoint: Error getting call intent: $e');
  }

  final number = intentData?['number'] as String? ?? 'Unknown';
  final rawName = intentData?['name'] as String? ?? '';
  final name = rawName.isNotEmpty ? rawName : number;
  final incoming = intentData?['incoming'] as bool? ?? true;
  final callId = intentData?['callId'] as String?;
  final photo =
      intentData?['photo'] is Uint8List
          ? intentData!['photo'] as Uint8List
          : null;

  debugPrint(
    'callEntrypoint: Running with number=$number, name=$name, incoming=$incoming',
  );

  // Wrap runApp in a Zone to catch any runtime errors
  runZonedGuarded(
    () => runApp(
      _CallFallbackWrapper(
        number: number,
        name: name,
        isIncoming: incoming,
        callId: callId,
        photo: photo,
      ),
    ),
    (error, stack) {
      debugPrint('callEntrypoint: Uncaught error: $error\n$stack');
    },
  );
}

/// Wraps the real CallOverlay with an ErrorWidget fallback so the screen
/// never goes completely blank if something throws.
class _CallFallbackWrapper extends StatefulWidget {
  final String number;
  final String name;
  final bool isIncoming;
  final String? callId;
  final Uint8List? photo;

  const _CallFallbackWrapper({
    required this.number,
    required this.name,
    required this.isIncoming,
    this.callId,
    this.photo,
  });

  @override
  State<_CallFallbackWrapper> createState() => _CallFallbackWrapperState();
}

class _CallFallbackWrapperState extends State<_CallFallbackWrapper> {
  late String _number;
  late String _name;
  late bool _isIncoming;
  String? _callId;
  Uint8List? _photo;

  @override
  void initState() {
    super.initState();
    _number = widget.number;
    _name = widget.name;
    _isIncoming = widget.isIncoming;
    _callId = widget.callId;
    _photo = widget.photo;

    const intentChannel = MethodChannel(
      'com.colibry.phone/call_intent',
    );
    intentChannel.setMethodCallHandler(_onIntentMessage);
    // Ask once more after the first frame so a caller/photo lookup that
    // finished while the Flutter engine was starting is not missed.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        final latest = await intentChannel.invokeMethod<Map<dynamic, dynamic>>(
          'getCallIntent',
        );
        if (mounted) await _applyIntentArgs(latest);
      } catch (_) {}
    });
  }

  Future<dynamic> _onIntentMessage(MethodCall call) async {
    if (call.method != 'setCallIntent') return null;
    if (!mounted) return null;
    final args = call.arguments as Map<dynamic, dynamic>?;
    await _applyIntentArgs(args);
    return null;
  }

  Future<void> _applyIntentArgs(Map<dynamic, dynamic>? args) async {
    if (args == null || !mounted) return;
    final newNumber = args['number'] as String? ?? _number;
    final newName = args['name'] as String? ?? '';
    final callId = args['callId'] as String? ?? _callId;
    final incoming = args['incoming'] as bool? ?? _isIncoming;
    final rawPhoto = args['photo'];
    final newPhoto = rawPhoto is Uint8List ? rawPhoto : null;
    final resolvedName = newName.isEmpty ? newNumber : newName;
    if (newNumber == _number &&
        resolvedName == _name &&
        callId == _callId &&
        incoming == _isIncoming &&
        listEquals(newPhoto, _photo)) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _number = newNumber;
      _name = resolvedName;
      _callId = callId;
      _isIncoming = incoming;
      _photo = newPhoto;
    });
  }

  @override
  void dispose() {
    const MethodChannel(
      'com.colibry.phone/call_intent',
    ).setMethodCallHandler(null);
    super.dispose();
  }

  void _finish() {
    try {
      callService.finishActivity();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeService,
      builder: (_, __) {
        try {
          final t = themeService.currentTheme;
          return MaterialApp(
            navigatorKey: callNavigatorKey,
            title: 'Phone Call',
            debugShowCheckedModeBanner: false,
            theme: t.light,
            darkTheme: t.dark,
            themeMode: themeService.themeMode,
            builder: (ctx, child) {
              return child ?? _buildErrorFallback();
            },
            home: CallOverlay(
              key: ValueKey(_callId),
              data: CallOverlayData(
                number: _number,
                name: _name,
                isIncoming: _isIncoming,
                contactPhoto: _photo,
                onDismiss: _finish,
              ),
            ),
          );
        } catch (e) {
          debugPrint('CallFallbackWrapper build error: $e');
          return _buildErrorFallback();
        }
      },
    );
  }

  Widget _buildErrorFallback() {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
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
                  onPressed: _finish,
                  icon: const Icon(Icons.close),
                  label: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
