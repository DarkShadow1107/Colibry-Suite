import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'keypad_screen.dart';
import 'recents_screen.dart';
import 'contacts_screen.dart';
import 'favorites_screen.dart';
import 'settings_screen.dart';
import '../services/call_service.dart';
import '../services/navigation_service.dart';
import '../services/data_cache.dart';
import '../services/theme_service.dart';
import '../services/theme_colors.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final List<String> _titles = [
    'Favorites',
    'Recents',
    'Contacts',
    'Keypad',
    'Settings',
  ];
  final ValueNotifier<int> _recentsRefreshTrigger = ValueNotifier<int>(0);
  static const platform = MethodChannel('com.colibry.phone/dialer');
  StreamSubscription? _callStateSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openMissedCalls();
    _checkDefaultDialer();
    _callStateSub = callService.onCallStateChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _callStateSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _openMissedCalls();
      _checkDefaultDialer();
      _refreshCallData();
    }
  }

  Future<void> _openMissedCalls() async {
    try {
      final open = await platform.invokeMethod<bool>('consumeMissedCalls');
      if (mounted && open == true) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        _onTabChanged(1);
      }
    } on PlatformException {
      // Other platforms may not have a Telecom notification.
    } on MissingPluginException {
      return;
    }
  }

  Future<void> _refreshCallData() async {
    await dataCache.refreshCallLogs();
    if (mounted) setState(() {});
  }

  Future<void> _checkDefaultDialer() async {
    try {
      final bool isDefault = await platform.invokeMethod('checkDefaultDialer');
      if (mounted && !isDefault) {
        _showDefaultDialerPrompt();
      }
    } catch (e) {
      debugPrint("Error checking default dialer: $e");
    }
  }

  void _showDefaultDialerPrompt() {
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      final scaffold = ScaffoldMessenger.of(context);
      scaffold.showSnackBar(
        SnackBar(
          content: const Text('Set this app as your default dialer?'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'SET',
            onPressed: () async {
              try {
                final result = await platform.invokeMethod(
                  'openDefaultDialerSettings',
                );
                if (result != true) {
                  await platform.invokeMethod('requestDefaultDialer');
                }
                await Future.delayed(const Duration(seconds: 1));
                _checkDefaultDialer();
              } catch (e) {
                debugPrint("Error opening default dialer settings: $e");
              }
            },
          ),
        ),
      );
    });
  }

  void _onTabChanged(int index) {
    if (index != _selectedIndex) {
      setState(() => _selectedIndex = index);
      if (index == 1) _recentsRefreshTrigger.value++;
    }
  }

  bool get _hasActiveCall {
    final s = callService.currentState;
    final hasOverlay = callService.lastCallOverlay != null;
    return hasOverlay &&
        (s == NativeCallState.active ||
            s == NativeCallState.dialing ||
            s == NativeCallState.ringing ||
            s == NativeCallState.connecting);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final callData = callService.lastCallOverlay;

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Theme-specific background
          _buildThemeBackground(colors),
          // Content
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_hasActiveCall && callData != null)
                  GestureDetector(
                    onTap:
                        () => showCallScreenRoute(
                          number: callData.number,
                          name: callData.name,
                          isIncoming: callData.isIncoming,
                        ),
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: colors.success.withAlpha(30),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.success.withAlpha(80)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: colors.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Return to call with ${callData.name}',
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(Icons.call, color: colors.success, size: 20),
                        ],
                      ),
                    ),
                  ),
                if (_selectedIndex != 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                    child: Text(
                      _titles[_selectedIndex],
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 16),
                Expanded(
                  child: IndexedStack(
                    index: _selectedIndex,
                    children: [
                      const FavoritesScreen(),
                      RecentsScreen(refreshTrigger: _recentsRefreshTrigger),
                      const ContactsScreen(),
                      const KeypadScreen(),
                      const SettingsScreen(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildNavBar(colors),
    );
  }

  Widget _buildNavBar(AppSemanticColors colors) {
    final nav = NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onTabChanged,
      height: 70,
      elevation: 0,
      backgroundColor: colors.navBackground,
      indicatorColor: colors.navIndicator,
      animationDuration: const Duration(milliseconds: 200),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.star_outline),
          selectedIcon: Icon(Icons.star),
          label: 'Favorites',
        ),
        NavigationDestination(
          icon: Icon(Icons.history_outlined),
          selectedIcon: Icon(Icons.history),
          label: 'Recents',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Contacts',
        ),
        NavigationDestination(
          icon: Icon(Icons.dialpad_outlined),
          selectedIcon: Icon(Icons.dialpad),
          label: 'Keypad',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
          label: 'Settings',
        ),
      ],
    );

    if (!themeService.isFrostedGlass) return nav;

    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colors.divider.withAlpha(80), width: 0.5),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onTabChanged,
            height: 70,
            elevation: 0,
            backgroundColor: colors.navBackground.withAlpha(140),
            indicatorColor: colors.navIndicator,
            animationDuration: const Duration(milliseconds: 200),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.star_outline),
                selectedIcon: Icon(Icons.star),
                label: 'Favorites',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history),
                label: 'Recents',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Contacts',
              ),
              NavigationDestination(
                icon: Icon(Icons.dialpad_outlined),
                selectedIcon: Icon(Icons.dialpad),
                label: 'Keypad',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeBackground(AppSemanticColors colors) {
    if (themeService.isFrostedGlass) {
      return const SizedBox.shrink();
    }
    return Container(
      // Use an opaque color to prevent any window background from showing through.
      color: colors.scaffold.withValues(alpha: 1.0),
    );
  }
}
