import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'speed_dial_screen.dart';
import 'blocked_numbers_screen.dart';
import 'help_feedback_screen.dart';
import 'ringtone_screen.dart';
import 'icon_picker_screen.dart';
import '../services/theme_service.dart';
import '../services/theme_colors.dart';
import '../services/settings_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:zenith_ui/support.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  static const _dialer = MethodChannel('com.colibry.phone/dialer');
  bool _swipeEnabled = true;
  bool _hapticEnabled = true;
  bool _showCallerId = true;
  bool _callRecording = false;
  bool _spamProtection = true;
  bool _quietRingOnPickup = false;
  bool _pocketMode = false;
  bool _flipForSpeaker = false;
  Map<String, dynamic> _dnd = const {};
  bool _notificationsEnabled = false;
  bool? _fullScreenAllowed;
  bool _persistentBanner = false;
  String _defaultApp = 'Phone';

  @override
  void initState() {
    super.initState();
    _quietRingOnPickup = settingsService.getQuietRingOnPickup();
    _pocketMode = settingsService.getPocketMode();
    _flipForSpeaker = settingsService.getFlipForSpeaker();
    WidgetsBinding.instance.addObserver(this);
    _checkNotificationPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkNotificationPermission();
  }

  Future<void> _checkNotificationPermission() async {
    final granted = await Permission.notification.isGranted;
    final overlay = Platform.isAndroid && await Permission.systemAlertWindow.isGranted;
    Map<String, dynamic>? dnd;
    bool? fullScreen;
    if (Platform.isAndroid) {
      try {
        fullScreen = await _dialer.invokeMethod<bool>('canUseFullScreenIntent');
        dnd = await _dialer.invokeMapMethod<String, dynamic>(
          'getDndCallSettings',
        );
      } on PlatformException catch (e) {
        debugPrint('Unable to read Android call alert settings: $e');
      }
    }
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = granted;
      _persistentBanner = overlay;
      _fullScreenAllowed = fullScreen;
      _dnd = dnd ?? const {};
    });
  }

  Future<void> _openDndSettings([String action = 'openDndCallSettings']) async {
    try {
      if (await _dialer.invokeMethod<bool>(action) == true) return;
    } on PlatformException catch (e) {
      debugPrint('Unable to open Android call exceptions: $e');
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Open Android Settings → Do Not Disturb → Calls.'),
        ),
      );
    }
  }

  String get _allowedCallers => switch (_dnd['callers']) {
    'favorites' => 'Favorites only',
    'contacts' => 'All contacts, including favorites',
    'everyone' => 'Everyone',
    'none' => 'No callers',
    _ => 'Choose who can call in Android settings',
  };

  String get _repeatCallers => switch (_dnd['repeated']) {
    true => 'On · A second call within 15 minutes can ring',
    false => 'Off · Tap to allow a second call within 15 minutes',
    _ => 'Allow a second call within 15 minutes in Android settings',
  };

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        _buildSection(context, 'Call Settings', [
          _buildTile(
            context,
            icon: Icons.swipe_outlined,
            title: 'Swipe to call/message',
            subtitle: 'Swipe contacts to quickly act',
            trailing: Switch(
              value: _swipeEnabled,
              onChanged: (v) => setState(() => _swipeEnabled = v),
            ),
          ),
          _buildTile(
            context,
            icon: Icons.vibration,
            title: 'Haptic feedback',
            subtitle: 'Vibrate on keypad touch',
            trailing: Switch(
              value: _hapticEnabled,
              onChanged: (v) => setState(() => _hapticEnabled = v),
            ),
          ),
          _buildTile(
            context,
            icon: Icons.perm_identity,
            title: 'Show caller ID',
            subtitle: 'Display your number to recipients',
            trailing: Switch(
              value: _showCallerId,
              onChanged: (v) => setState(() => _showCallerId = v),
            ),
          ),
          _buildTile(
            context,
            icon: Icons.fiber_manual_record,
            title: 'Call recording',
            subtitle: 'Automatically record calls',
            trailing: Switch(
              value: _callRecording,
              onChanged: (v) => setState(() => _callRecording = v),
            ),
          ),
          _buildTile(
            context,
            icon: Icons.volume_mute_outlined,
            title: 'Quiet ring on pickup',
            subtitle: 'Soften this ring when you lift a resting phone',
            trailing: Switch(
              value: _quietRingOnPickup,
              onChanged: (v) async {
                await settingsService.setQuietRingOnPickup(v);
                setState(() => _quietRingOnPickup = v);
              },
            ),
          ),
          _buildTile(
            context,
            icon: Icons.local_mall_outlined,
            title: 'Pocket mode',
            subtitle: 'Boost this ring while covered, on supported devices',
            trailing: Switch(
              value: _pocketMode,
              onChanged: (v) async {
                await settingsService.setPocketMode(v);
                setState(() => _pocketMode = v);
              },
            ),
          ),
          _buildTile(
            context,
            icon: Icons.screen_rotation_outlined,
            title: 'Flip for speaker',
            subtitle: 'Turn over phone to activate speaker',
            trailing: Switch(
              value: _flipForSpeaker,
              onChanged: (v) async {
                await settingsService.setFlipForSpeaker(v);
                setState(() => _flipForSpeaker = v);
              },
            ),
          ),
        ]),

        _buildSection(context, 'Default Apps', [
          _buildTile(
            context,
            icon: Icons.phone_android,
            title: 'Default calling app',
            subtitle: _defaultApp,
            onTap: () => _showAppPicker(context),
          ),
        ]),

        _buildSection(context, 'Speed Dial', [
          _buildTile(
            context,
            icon: Icons.speed,
            title: 'Manage speed dial',
            subtitle: 'Configure long-press shortcuts',
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder:
                      (context, animation, secondaryAnimation) =>
                          const SpeedDialScreen(),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          SlideTransition(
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
          ),
        ]),

        _buildSection(context, 'Privacy', [
          _buildTile(
            context,
            icon: Icons.block,
            title: 'Blocked numbers',
            subtitle: 'Manage blocked callers',
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder:
                      (context, animation, secondaryAnimation) =>
                          const BlockedNumbersScreen(),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          SlideTransition(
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
          ),
          _buildTile(
            context,
            icon: Icons.report_outlined,
            title: 'Spam protection',
            subtitle: _spamProtection ? 'Filtering enabled' : 'Disabled',
            trailing: Switch(
              value: _spamProtection,
              onChanged: (v) => setState(() => _spamProtection = v),
            ),
          ),
        ]),

        _buildSection(context, 'Sound & Vibration', [
          _buildTile(
            context,
            icon: Icons.volume_up_outlined,
            title: 'Ring volume',
            subtitle: 'Adjust the ring volume in Android sound settings',
            onTap: () async {
              final opened = await _dialer.invokeMethod<bool>('openSoundSettings');
              if (opened != true && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Open Android Settings → Sound to adjust ring volume.')),
                );
              }
            },
          ),
          _buildTile(
            context,
            icon: Icons.volume_up_outlined,
            title: 'Dial pad tones',
            trailing: Switch(value: true, onChanged: (v) {}),
          ),
          _buildTile(
            context,
            icon: Icons.ring_volume_outlined,
            title: 'Phone ringtone',
            subtitle: _ringtoneLabel,
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder:
                      (context, animation, secondaryAnimation) =>
                          const RingtoneScreen(),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          SlideTransition(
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
          ),
        ]),

        _buildSection(context, 'Permissions', [
          _buildTile(
            context,
            icon: Icons.layers_outlined,
            title: 'Display over other apps',
            subtitle: _persistentBanner
                ? 'On · Persistent banner with Automatic or Heads-up alerts'
                : 'Allow a persistent call banner over maps and other apps',
            onTap: () async {
              if (await Permission.systemAlertWindow.isGranted) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Permission already granted')),
                  );
                }
              } else {
                await Permission.systemAlertWindow.request();
              }
            },
          ),
        ]),

        _buildSection(context, 'Notifications', [
          _buildTile(
            context,
            icon: Icons.notifications_outlined,
            title: 'App notifications',
            subtitle: _notifStatusLabel,
            onTap: () async {
              final hasPermission = await Permission.notification.isGranted;
              if (!hasPermission) {
                final granted = await Permission.notification.request();
                if (mounted) {
                  setState(() => _notificationsEnabled = granted.isGranted);
                  if (!granted.isGranted) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Notification permission is required for call alerts. Please enable it in Settings.',
                        ),
                      ),
                    );
                  }
                }
              } else {
                try {
                  const platform = MethodChannel(
                    'com.colibry.phone/dialer',
                  );
                  await platform.invokeMethod('openNotificationSettings');
                } catch (e) {
                  debugPrint(
                    'SettingsScreen: Error opening notification settings: $e',
                  );
                  await openAppSettings();
                }
              }
            },
          ),
          if (Platform.isAndroid) ...[
            _buildTile(
              context,
              icon: Icons.star_outline,
              title: 'Calls allowed during Do Not Disturb',
              subtitle: _allowedCallers,
              onTap: _openDndSettings,
            ),
            _buildTile(
              context,
              icon: Icons.repeat,
              title: 'Repeat callers during Do Not Disturb',
              subtitle: _repeatCallers,
              onTap: _openDndSettings,
            ),
            if (_dnd['needsAccess'] == true)
              _buildTile(
                context,
                icon: Icons.do_not_disturb_on_outlined,
                title: 'Do Not Disturb access',
                subtitle: 'Allow Phone to read your Android call exceptions',
                onTap: () => _openDndSettings('openDndPolicySettings'),
              ),
            if (_dnd['restricted'] == true)
              _buildTile(
                context,
                icon: Icons.do_not_disturb_on_outlined,
                title: 'Calls silenced by Android',
                subtitle: 'Alarms only and Total silence block call exceptions',
                onTap: _openDndSettings,
              ),
            if (_dnd['muted'] == true)
              _buildTile(
                context,
                icon: Icons.volume_off_outlined,
                title: 'Do Not Disturb call sound is off',
                subtitle: 'Enable sound for calls allowed by Android',
                onTap: () => _openDndSettings('openDndChannelSettings'),
              ),
          ],
          _buildTile(
            context,
            icon: Icons.notifications_active_outlined,
            title: 'Call alert style',
            subtitle: _notificationStyleLabel,
            onTap: _showNotificationStylePicker,
          ),
          _buildTile(
            context,
            icon: Icons.fullscreen,
            title: 'Full-screen call alerts',
            subtitle: _fullScreenAllowed == false
                ? 'Off · Tap to allow calls to wake the lock screen'
                : 'Wake the screen for incoming calls',
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                const platform = MethodChannel('com.colibry.phone/dialer');
                final allowed =
                    await platform.invokeMethod<bool>(
                      'canUseFullScreenIntent',
                    ) ??
                    true;
                if (!allowed) {
                  await platform.invokeMethod('requestFullScreenIntent');
                } else {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Full-screen call alerts are allowed'),
                    ),
                  );
                }
              } catch (e) {
                debugPrint(
                  'SettingsScreen: Error opening full-screen intent settings: $e',
                );
              }
            },
          ),
        ]),

        _buildSection(context, 'Appearance', [
          _buildTile(
            context,
            icon: themeService.styleIcon,
            title: 'Theme Style',
            subtitle: _styleLabel,
            onTap: _showStylePicker,
          ),
          _buildTile(
            context,
            icon: themeService.brightness.icon,
            title: 'Appearance',
            subtitle: themeService.brightness.label,
            onTap: _showBrightnessPicker,
          ),
          _buildTile(
            context,
            icon: themeService.animStyle.icon,
            title: 'Animations',
            subtitle: themeService.animStyle.label,
            isPreview: true,
            onTap: _showAnimStylePicker,
          ),
          _buildTile(
            context,
            icon: Icons.palette_outlined,
            title: 'Accent Color',
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: themeService.accentColor,
                shape: BoxShape.circle,
                border: Border.all(color: context.colors.divider),
              ),
            ),
            onTap: _showColorPicker,
          ),
          _buildTile(
            context,
            icon: Icons.speed,
            title: 'Animation Speed',
            subtitle: _animLabel(themeService.animSpeed),
            onTap: _showAnimPicker,
          ),
          _buildTile(
            context,
            icon: themeService.callBgStyle.icon,
            title: 'Call Background',
            subtitle:
                themeService.callBgStyle == CallBgStyle.custom
                    ? 'Custom image'
                    : themeService.callBgStyle.label,
            onTap: _showCallBgPicker,
          ),
          _buildTile(
            context,
            icon: Icons.apps_outlined,
            title: 'App Icon',
            subtitle: 'Change launcher icon',
            isPreview: true,
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder:
                      (context, animation, secondaryAnimation) =>
                          const IconPickerScreen(),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          SlideTransition(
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
          ),
        ]),

        _buildSection(context, 'About', [
          _buildTile(
            context,
            icon: Icons.info_outline,
            title: 'App version',
            subtitle: '0.96.3 Beta',
          ),
          _buildTile(
            context,
            icon: Icons.help_outline,
            title: 'Help & Feedback',
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder:
                      (context, animation, secondaryAnimation) =>
                          const HelpFeedbackScreen(),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          SlideTransition(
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
          ),
          _buildTile(
            context,
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy policy',
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder:
                      (context, animation, secondaryAnimation) =>
                          const ZenithLegalDocumentScreen(
                            profile: ZenithSupportProfiles.phone,
                            document: ZenithLegalDocument.privacy,
                          ),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          SlideTransition(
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
          ),
          _buildTile(
            context,
            icon: Icons.description_outlined,
            title: 'Terms of Use',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => const ZenithLegalDocumentScreen(
                        profile: ZenithSupportProfiles.phone,
                        document: ZenithLegalDocument.terms,
                      ),
                ),
              );
            },
          ),
        ]),
        const SizedBox(height: 100),
      ],
    );
  }

  Widget _buildSection(
    BuildContext context,
    String title,
    List<Widget> children,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 20, bottom: 12),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: context.colors.accent,
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 1.2,
            ),
          ),
        ),
        ...children.map(
          (child) =>
              Padding(padding: const EdgeInsets.only(bottom: 8), child: child),
        ),
      ],
    );
  }

  Widget _buildTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    bool isPreview = false,
  }) {
    final colors = context.colors;
    final isGlass = themeService.isGlassTheme;

    Widget titleWidget =
        isPreview
            ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accentDim,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: colors.accent.withAlpha(80),
                      width: 0.5,
                    ),
                  ),
                  child: Text(
                    'PREVIEW',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      color: colors.accent,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            )
            : Text(title, style: const TextStyle(fontWeight: FontWeight.w500));

    Widget card = Card(
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isGlass ? 24 : 20),
        side: BorderSide(color: colors.divider),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.accentDim,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: colors.accent),
        ),
        title: titleWidget,
        subtitle:
            subtitle != null
                ? Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                )
                : null,
        trailing:
            trailing ??
            (onTap != null
                ? Icon(Icons.chevron_right, size: 20, color: colors.textHint)
                : null),
        onTap: onTap,
      ),
    );

    if (isGlass) {
      return ClipRRect(borderRadius: BorderRadius.circular(24), child: card);
    }
    return card;
  }

  void _showAppPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (context) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.only(bottom: 20),
                color: context.colors.surface,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.colors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Choose default app',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.colors.accentDim,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.phone, color: context.colors.accent),
                      ),
                      title: const Text('Phone System'),
                      trailing:
                          _defaultApp == 'Phone'
                              ? Icon(
                                Icons.check_circle,
                                color: context.colors.success,
                              )
                              : null,
                      onTap: () {
                        setState(() => _defaultApp = 'Phone');
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.colors.success.withAlpha(20),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.phone_android,
                          color: context.colors.success,
                        ),
                      ),
                      title: const Text('WhatsApp'),
                      trailing:
                          _defaultApp == 'WhatsApp'
                              ? Icon(
                                Icons.check_circle,
                                color: context.colors.success,
                              )
                              : null,
                      onTap: () {
                        setState(() => _defaultApp = 'WhatsApp');
                        Navigator.pop(context);
                      },
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  String get _styleLabel {
    switch (themeService.style) {
      case AppThemeStyle.frostedGlass:
        return 'Frosted Glass';
      case AppThemeStyle.oneUI:
        return 'One UI';
      case AppThemeStyle.pixel:
        return 'Pixel';
      case AppThemeStyle.material:
        return 'Material UI';
      case AppThemeStyle.zenith:
        return 'Colibry';
      case AppThemeStyle.custom:
        return 'Customize';
    }
  }

  String get _ringtoneLabel => settingsService.getRingtoneName() ?? 'Default';

  String get _notifStatusLabel =>
      _notificationsEnabled ? 'Manage notifications' : 'Tap to enable';
  String get _notificationStyleLabel {
    switch (settingsService.getNotificationStyle()) {
      case 'full_screen':
        return 'Full-screen call screen';
      case 'heads_up':
        return 'Heads-up card';
      default:
        return 'Automatic';
    }
  }

  void _showStylePicker() {
    final themes = {
      AppThemeStyle.frostedGlass: 'Translucent panels and soft blur',
      AppThemeStyle.oneUI: 'Samsung-inspired spacious controls',
      AppThemeStyle.pixel: 'Google-inspired Material You',
      AppThemeStyle.material: 'Clean Material Design 3 surfaces',
      AppThemeStyle.zenith: 'Aurora accents and deep-blue surfaces',
    };
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.only(bottom: 20),
                color: ctx.colors.surface,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.colors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Theme Style',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final s in AppThemeStyle.values.where(
                      (v) => v != AppThemeStyle.custom,
                    ))
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: (themeService.style == s
                                    ? ctx.colors.accent
                                    : ctx.colors.textHint)
                                .withAlpha(20),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _iconFor(s),
                            color:
                                themeService.style == s
                                    ? ctx.colors.accent
                                    : null,
                            size: 22,
                          ),
                        ),
                        title: Text(
                          _labelFor(s),
                          style: TextStyle(
                            fontWeight:
                                themeService.style == s
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                          ),
                        ),
                        subtitle: Text(
                          themes[s]!,
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing:
                            themeService.style == s
                                ? Icon(
                                  Icons.check_circle,
                                  color: ctx.colors.accent,
                                )
                                : const SizedBox(width: 24),
                        onTap: () async {
                          await themeService.setStyle(s);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          setState(() {});
                        },
                      ),
                    const Divider(height: 32),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: (themeService.isCustom
                                  ? ctx.colors.accent
                                  : ctx.colors.textHint)
                              .withAlpha(20),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.palette,
                          color:
                              themeService.isCustom ? ctx.colors.accent : null,
                          size: 22,
                        ),
                      ),
                      title: Text(
                        'Customize',
                        style: TextStyle(
                          fontWeight:
                              themeService.isCustom
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                        ),
                      ),
                      subtitle: const Text(
                        'Custom look & feel',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing:
                          themeService.isCustom
                              ? Icon(
                                Icons.check_circle,
                                color: ctx.colors.accent,
                              )
                              : const SizedBox(width: 24),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showCustomizeMenu();
                      },
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  void _showCustomizeMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.all(24),
                color: ctx.colors.surface,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.colors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Customize Theme',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      leading: const Icon(Icons.palette_outlined),
                      title: const Text('Accent Color'),
                      trailing: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: themeService.accentColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: ctx.colors.divider),
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showColorPicker();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.check_circle),
                      title: const Text('Apply Custom'),
                      subtitle: const Text('Use this personalized look'),
                      onTap: () async {
                        await themeService.setStyle(AppThemeStyle.custom);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  String _labelFor(AppThemeStyle s) {
    switch (s) {
      case AppThemeStyle.frostedGlass:
        return 'Frosted Glass';
      case AppThemeStyle.oneUI:
        return 'One UI';
      case AppThemeStyle.pixel:
        return 'Pixel';
      case AppThemeStyle.material:
        return 'Material UI';
      case AppThemeStyle.zenith:
        return 'Colibry';
      case AppThemeStyle.custom:
        return 'Customize';
    }
  }

  IconData _iconFor(AppThemeStyle s) {
    switch (s) {
      case AppThemeStyle.frostedGlass:
        return Icons.blur_on;
      case AppThemeStyle.oneUI:
        return Icons.auto_awesome;
      case AppThemeStyle.pixel:
        return Icons.auto_awesome_mosaic;
      case AppThemeStyle.material:
        return Icons.layers;
      case AppThemeStyle.zenith:
        return Icons.nightlight_round;
      case AppThemeStyle.custom:
        return Icons.palette;
    }
  }

  void _showNotificationStylePicker() {
    const styles = <String, String>{
      'auto': 'Automatic',
      'full_screen': 'Full-screen call screen',
      'heads_up': 'Heads-up card',
    };
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => Container(
            padding: const EdgeInsets.only(top: 16, bottom: 24),
            decoration: BoxDecoration(
              color: ctx.colors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Call alert style',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const SizedBox(height: 8),
                for (final entry in styles.entries)
                  ListTile(
                    leading: Icon(
                      entry.key == 'heads_up'
                          ? Icons.notifications
                          : Icons.call,
                    ),
                    title: Text(entry.value),
                    subtitle: Text(
                      entry.key == 'heads_up'
                          ? 'Keep a banner over other apps with overlay access'
                          : entry.key == 'full_screen'
                          ? 'Open Phone immediately for every call'
                          : 'Full screen when locked, heads-up while unlocked',
                    ),
                    trailing:
                        settingsService.getNotificationStyle() == entry.key
                            ? Icon(Icons.check_circle, color: ctx.colors.accent)
                            : null,
                    onTap: () async {
                      await settingsService.setNotificationStyle(entry.key);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      setState(() {});
                    },
                  ),
              ],
            ),
          ),
    );
  }

  void _showAnimStylePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.only(bottom: 20),
                color: ctx.colors.surface,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.colors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Animation Style',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final a in AnimStyle.values) _animListItem(a, ctx),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  Widget _animListItem(AnimStyle a, BuildContext ctx) {
    final isSelected = themeService.animStyle == a;
    final colors = ctx.colors;
    return InkWell(
      onTap: () async {
        await themeService.setAnimStyle(a);
        if (!ctx.mounted) return;
        Navigator.pop(ctx);
        setState(() {});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: (isSelected ? colors.accent : colors.textHint).withAlpha(
                  20,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                a.icon,
                color: isSelected ? colors.accent : colors.textHint,
                size: 22,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.label,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 16,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 28,
                    child: _AnimPreviewWidget(style: a, color: colors.accent),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 32,
              child:
                  isSelected
                      ? Icon(Icons.check_circle, color: colors.accent, size: 24)
                      : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  void _showBrightnessPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.only(bottom: 20),
                color: ctx.colors.surface,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.colors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Appearance',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final b in ThemeBrightness.values)
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: (themeService.brightness == b
                                    ? ctx.colors.accent
                                    : ctx.colors.textHint)
                                .withAlpha(20),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            b.icon,
                            color:
                                themeService.brightness == b
                                    ? ctx.colors.accent
                                    : null,
                          ),
                        ),
                        title: Text(b.label),
                        trailing:
                            themeService.brightness == b
                                ? Icon(
                                  Icons.check_circle,
                                  color: ctx.colors.accent,
                                )
                                : const SizedBox(width: 24),
                        onTap: () async {
                          await themeService.setBrightness(b);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          setState(() {});
                        },
                      ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  void _showColorPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.all(24),
                color: ctx.colors.surface,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.colors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Accent Color',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children:
                          accentPalette.map((c) {
                            final sel =
                                themeService.accentColor.toARGB32() ==
                                c.toARGB32();
                            return GestureDetector(
                              onTap: () async {
                                await themeService.setAccentColor(c);
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                setState(() {});
                              },
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border:
                                      sel
                                          ? Border.all(
                                            color: Colors.white,
                                            width: 3,
                                          )
                                          : null,
                                  boxShadow:
                                      sel
                                          ? [
                                            BoxShadow(
                                              color: c.withAlpha(80),
                                              blurRadius: 12,
                                              spreadRadius: 2,
                                            ),
                                          ]
                                          : null,
                                ),
                                child:
                                    sel
                                        ? const Icon(
                                          Icons.check,
                                          color: Colors.white,
                                          size: 24,
                                        )
                                        : null,
                              ),
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  String _animLabel(double speed) {
    if (speed <= 0.5) return 'Slow';
    if (speed >= 1.5) return 'Fast';
    return 'Normal';
  }

  void _showAnimPicker() {
    double v = themeService.animSpeed;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setM) => ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      color: ctx.colors.surface,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: ctx.colors.divider,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Animation Speed',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              const Text('Slow'),
                              Expanded(
                                child: Slider(
                                  value: v,
                                  min: 0.3,
                                  max: 2.0,
                                  divisions: 17,
                                  label: _animLabel(v),
                                  onChanged: (x) => setM(() => v = x),
                                ),
                              ),
                              const Text('Fast'),
                            ],
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () async {
                              await themeService.setAnimSpeed(v);
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              setState(() {});
                            },
                            child: const Text('Apply'),
                          ),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
    );
  }

  bool _hasValidCustomBg() {
    final path = themeService.customCallBgPath;
    return path != null && path.isNotEmpty && File(path).existsSync();
  }

  void _showCallBgPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder:
          (sheetCtx) => ListenableBuilder(
            listenable: themeService,
            builder:
                (ctx, _) => ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 20),
                      color: ctx.colors.surface,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 12),
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: ctx.colors.divider,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Call Background',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Choose animation or your own image',
                            style: TextStyle(
                              fontSize: 13,
                              color: ctx.colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 280,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              itemCount: CallBgStyle.values.length,
                              itemBuilder: (context, index) {
                                final style = CallBgStyle.values[index];
                                final isSelected =
                                    themeService.callBgStyle == style;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: GestureDetector(
                                    onTap: () async {
                                      if (style == CallBgStyle.custom) {
                                        if (_hasValidCustomBg()) {
                                          await themeService.setCallBgStyle(
                                            CallBgStyle.custom,
                                          );
                                        } else {
                                          await _pickCustomCallBg();
                                        }
                                      } else {
                                        await themeService.setCallBgStyle(
                                          style,
                                        );
                                      }
                                      if (mounted) setState(() {});
                                    },
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 160,
                                          height: 200,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color:
                                                  isSelected
                                                      ? ctx.colors.accent
                                                      : ctx.colors.divider,
                                              width: isSelected ? 3 : 1,
                                            ),
                                            boxShadow:
                                                isSelected
                                                    ? [
                                                      BoxShadow(
                                                        color: ctx.colors.accent
                                                            .withAlpha(40),
                                                        blurRadius: 12,
                                                        spreadRadius: 2,
                                                      ),
                                                    ]
                                                    : null,
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child:
                                              style == CallBgStyle.custom
                                                  ? _buildCustomPreview(ctx)
                                                  : _CallBgPreview(
                                                    style: style,
                                                    accent: ctx.colors.accent,
                                                  ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isSelected) ...[
                                              Icon(
                                                Icons.check_circle,
                                                color: ctx.colors.accent,
                                                size: 16,
                                              ),
                                              const SizedBox(width: 4),
                                            ],
                                            Text(
                                              style.label,
                                              style: TextStyle(
                                                fontWeight:
                                                    isSelected
                                                        ? FontWeight.bold
                                                        : FontWeight.normal,
                                                fontSize: 13,
                                                color: ctx.colors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _pickCustomCallBg,
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                            ),
                            label: Text(
                              _hasValidCustomBg()
                                  ? 'Change custom image'
                                  : 'Choose custom image',
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Done'),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
    );
  }

  Widget _buildCustomPreview(BuildContext ctx) {
    final path = themeService.customCallBgPath;
    if (path != null && path.isNotEmpty && File(path).existsSync()) {
      return Image.file(
        File(path),
        key: ValueKey(path),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _customPreviewPlaceholder(ctx),
      );
    }
    return _customPreviewPlaceholder(ctx);
  }

  Widget _customPreviewPlaceholder(BuildContext ctx) {
    return Container(
      color: ctx.colors.surfaceAlt,
      child: Center(
        child: Icon(
          Icons.add_photo_alternate,
          color: ctx.colors.textHint,
          size: 48,
        ),
      ),
    );
  }

  String _imageExtension(String path) {
    final lower = path.toLowerCase();
    for (final ext in ['.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp']) {
      if (lower.endsWith(ext)) return ext;
    }
    return '.jpg';
  }

  Future<void> _pickCustomCallBg() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2160,
        maxHeight: 2160,
        imageQuality: 92,
      );
      if (picked == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final dest = File(
        '${dir.path}${Platform.pathSeparator}call_bg_${DateTime.now().millisecondsSinceEpoch}${_imageExtension(picked.path)}',
      );
      await File(picked.path).copy(dest.path);
      final oldPath = themeService.customCallBgPath;
      await themeService.setCustomCallBgPath(dest.path);
      await themeService.setCallBgStyle(CallBgStyle.custom);
      if (oldPath != null && oldPath.isNotEmpty && oldPath != dest.path) {
        try {
          final old = File(oldPath);
          if (await old.exists()) await old.delete();
        } catch (_) {}
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the selected background'),
        ),
      );
    }
  }
}

// ===========================================
// Animation Preview Widget
// ===========================================
class _AnimPreviewWidget extends StatefulWidget {
  final AnimStyle style;
  final Color color;
  const _AnimPreviewWidget({required this.style, required this.color});

  @override
  State<_AnimPreviewWidget> createState() => _AnimPreviewWidgetState();
}

class _AnimPreviewWidgetState extends State<_AnimPreviewWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final t = widget.style.curve.transform(_controller.value);
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: LinearGradient(
              colors: [
                widget.color.withAlpha((40 + t * 60).toInt()),
                widget.color.withAlpha((20 + t * 30).toInt()),
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 4 + t * 60,
                top: 4,
                child: Container(
                  width: 8 + t * 12,
                  height: 20,
                  decoration: BoxDecoration(
                    color: widget.color.withAlpha(180),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Positioned(
                left: 4 + (1 - t) * 40,
                top: 4,
                child: Container(
                  width: 6 + (1 - t) * 10,
                  height: 20,
                  decoration: BoxDecoration(
                    color: widget.color.withAlpha(100),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ===========================================
// Call Background Preview Widgets
// ===========================================
class _CallBgPreview extends StatefulWidget {
  final CallBgStyle style;
  final Color accent;
  const _CallBgPreview({required this.style, required this.accent});

  @override
  State<_CallBgPreview> createState() => _CallBgPreviewState();
}

class _CallBgPreviewState extends State<_CallBgPreview>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        switch (widget.style) {
          case CallBgStyle.gradient:
            return _gradientPreview();
          case CallBgStyle.pulse:
            return _pulsePreview();
          case CallBgStyle.wave:
            return _wavePreview();
          case CallBgStyle.particles:
            return _particlesPreview();
          case CallBgStyle.aurora:
            return _auroraPreview();
          case CallBgStyle.mesh:
            return _meshPreview();
          case CallBgStyle.custom:
            return Container(
              color: Colors.black12,
              child: Center(child: Icon(Icons.image, color: widget.accent)),
            );
        }
      },
    );
  }

  Widget _gradientPreview() {
    final t = _controller.value;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            widget.accent.withAlpha(80),
            HSLColor.fromAHSL(
              1,
              (t * 360) % 360,
              0.6,
              0.5,
            ).toColor().withAlpha(60),
            Colors.black.withAlpha(20),
          ],
        ),
      ),
    );
  }

  Widget _pulsePreview() {
    final t = _controller.value;
    return Container(
      color: Colors.black.withAlpha(20),
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (int i = 0; i < 3; i++)
            Container(
              width: 40 + ((t + i * 0.33) % 1.0) * 100,
              height: 40 + ((t + i * 0.33) % 1.0) * 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.accent.withAlpha(
                    (80 * (1 - ((t + i * 0.33) % 1.0))).toInt(),
                  ),
                  width: 2,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _wavePreview() {
    return CustomPaint(
      size: const Size(160, 200),
      painter: _WavePainter(t: _controller.value, color: widget.accent),
    );
  }

  Widget _particlesPreview() {
    final t = _controller.value;
    return Container(
      color: Colors.black.withAlpha(10),
      child: Stack(
        children: [
          for (int i = 0; i < 12; i++)
            Positioned(
              left:
                  (math.sin(t * 2 * math.pi + i * 0.8) * 0.5 + 0.5) * 140 + 10,
              top:
                  (math.cos(t * 1.5 * math.pi + i * 1.2) * 0.5 + 0.5) * 180 +
                  10,
              child: Container(
                width: 4 + (i % 3) * 2,
                height: 4 + (i % 3) * 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accent.withAlpha(100 + (i * 10)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _auroraPreview() {
    final t = _controller.value;
    return Container(
      decoration: BoxDecoration(
        gradient: SweepGradient(
          center: Alignment.center,
          transform: GradientRotation(t * math.pi * 2),
          colors: [
            widget.accent.withAlpha(40),
            Colors.purple.withAlpha(30),
            Colors.teal.withAlpha(30),
            widget.accent.withAlpha(40),
          ],
        ),
      ),
    );
  }

  Widget _meshPreview() {
    return CustomPaint(
      size: const Size(160, 200),
      painter: _MeshPainter(t: _controller.value, color: widget.accent),
    );
  }
}

class _WavePainter extends CustomPainter {
  final double t;
  final Color color;
  _WavePainter({required this.t, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke;
    for (int i = 0; i < 4; i++) {
      final path = Path();
      paint.color = color.withAlpha(80 - i * 15);
      for (double x = 0; x <= size.width; x++) {
        final y =
            size.height / 2 +
            math.sin(
                  (x / size.width) * math.pi * 4 + t * math.pi * 2 + i * 0.8,
                ) *
                (15 - i * 3);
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
  bool shouldRepaint(covariant _WavePainter old) => old.t != t;
}

class _MeshPainter extends CustomPainter {
  final double t;
  final Color color;
  _MeshPainter({required this.t, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..strokeWidth = 1.5;
    final cols = 5;
    final rows = 6;
    for (int i = 0; i <= cols; i++) {
      for (int j = 0; j <= rows; j++) {
        final x =
            (i / cols) * size.width + math.sin(t * math.pi * 2 + i + j) * 8;
        final y =
            (j / rows) * size.height +
            math.cos(t * math.pi * 2 + i * 0.5 + j) * 8;
        paint.color = color.withAlpha(
          60 + (math.sin(t * math.pi * 2 + i + j) * 40).toInt().abs(),
        );
        canvas.drawCircle(Offset(x, y), 3, paint);
        if (i < cols) {
          final x2 =
              ((i + 1) / cols) * size.width +
              math.sin(t * math.pi * 2 + (i + 1) + j) * 8;
          final y2 =
              (j / rows) * size.height +
              math.cos(t * math.pi * 2 + (i + 1) * 0.5 + j) * 8;
          paint.color = color.withAlpha(30);
          canvas.drawLine(Offset(x, y), Offset(x2, y2), paint);
        }
        if (j < rows) {
          final x2 =
              (i / cols) * size.width +
              math.sin(t * math.pi * 2 + i + (j + 1)) * 8;
          final y2 =
              ((j + 1) / rows) * size.height +
              math.cos(t * math.pi * 2 + i * 0.5 + (j + 1)) * 8;
          paint.color = color.withAlpha(30);
          canvas.drawLine(Offset(x, y), Offset(x2, y2), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MeshPainter old) => old.t != t;
}
