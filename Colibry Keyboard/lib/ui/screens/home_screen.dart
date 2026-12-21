import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/keyboard_theme.dart';
import '../../providers/clipboard_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/clipboard_service.dart';
import '../../services/keyboard_platform.dart';
import '../widgets/clipboard_panel.dart';
import '../widgets/keyboard_widget.dart';
import '../widgets/theme_preview.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _keyboardEnabled = false;
  final bool _showClipboard = false;
  bool _vibrateOnPress = true;
  bool _soundOnPress = false;
  bool _autoCapitalize = true;
  bool _popupOnKeyPress = true;
  bool _showNumberRow = true;
  bool _predictionEnabled = true;
  String _autocorrectMode = 'apply';
  int _clipboardExpiryMinutes = ClipboardService.defaultExpiryMinutes;
  String _oneHandedMode = "none";
  int _verticalOffset = 0;

  final TextEditingController _previewController = TextEditingController(
    text: 'Tap here to try the keyboard...',
  );

  @override
  void initState() {
    super.initState();
    unawaited(_loadPreferences());
    unawaited(_refreshKeyboardStatus());
  }

  @override
  void dispose() {
    _previewController.dispose();
    super.dispose();
  }

  int _snapVerticalOffset(num value) =>
      ((value.toInt().clamp(0, 160) / 5).round() * 5).clamp(0, 160).toInt();

  Future<void> _loadPreferences() async {
    try {
      final prefs = await KeyboardPlatform.getAllPreferences();
      if (!mounted) return;
      final expiryMinutes = await context
          .read<ClipboardService>()
          .expiryMinutes;
      if (!mounted) return;
      setState(() {
        _vibrateOnPress = prefs['vibrate_on_press'] as bool? ?? true;
        _soundOnPress = prefs['sound_on_press'] as bool? ?? false;
        _autoCapitalize = prefs['auto_capitalize'] as bool? ?? true;
        _popupOnKeyPress = prefs['popup_on_key_press'] as bool? ?? true;
        _showNumberRow = prefs['show_number_row'] as bool? ?? true;
        _predictionEnabled = prefs['prediction_enabled'] as bool? ?? true;
        _autocorrectMode = prefs['autocorrect_mode'] == 'suggestions'
            ? 'suggestions'
            : 'apply';
        _clipboardExpiryMinutes = expiryMinutes;
        _oneHandedMode = prefs['one_handed_mode'] as String? ?? "none";
        _verticalOffset = _snapVerticalOffset(
          (prefs['keyboard_vertical_offset'] as num?) ?? 0,
        );
      });
    } catch (error, stackTrace) {
      debugPrint('[Home] Failed to load settings: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _showCustomClipboardExpiry() async {
    final controller = TextEditingController(
      text: _clipboardExpiryMinutes > 0 ? '$_clipboardExpiryMinutes' : '15',
    );
    String? errorText;
    try {
      final minutes = await showDialog<int>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (_, setDialogState) => AlertDialog(
            title: const Text('Custom clipboard timeout'),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 5,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Minutes',
                helperText: 'Choose from 1 to 10,080 minutes.',
                errorText: errorText,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final parsed = int.tryParse(controller.text.trim());
                  if (parsed == null || parsed < 1 || parsed > 10080) {
                    setDialogState(() {
                      errorText = 'Enter a whole number from 1 to 10,080.';
                    });
                    return;
                  }
                  Navigator.pop(dialogContext, parsed);
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );
      if (!mounted) return;
      if (minutes != null) await _setClipboardExpiry(minutes);
    } finally {
      controller.dispose();
    }
  }

  List<int> _clipboardExpiryChoices() {
    final choices = {...clipboardExpiryOptions};
    if (_clipboardExpiryMinutes > 0) choices.add(_clipboardExpiryMinutes);
    final sorted = choices.toList()..sort();
    return [...sorted, -1];
  }

  Future<void> _setPref(String key, Object? value) async {
    await KeyboardPlatform.setPreference(key, value);
    if (!mounted) return;
    setState(() {
      switch (key) {
        case 'vibrate_on_press':
          _vibrateOnPress = value as bool;
          break;
        case 'sound_on_press':
          _soundOnPress = value as bool;
          break;
        case 'auto_capitalize':
          _autoCapitalize = value as bool;
          break;
        case 'popup_on_key_press':
          _popupOnKeyPress = value as bool;
          break;
        case 'show_number_row':
          _showNumberRow = value as bool;
          break;
        case 'prediction_enabled':
          _predictionEnabled = value as bool;
          break;
        case 'autocorrect_mode':
          _autocorrectMode = value as String;
          break;
        case 'one_handed_mode':
          _oneHandedMode = value as String;
          break;
        case 'keyboard_vertical_offset':
          _verticalOffset = _snapVerticalOffset(value as num);
          break;
      }
    });
  }

  Future<void> _setClipboardExpiry(int minutes) async {
    try {
      final service = context.read<ClipboardService>();
      final provider = context.read<ClipboardProvider>();
      await service.setExpiryMinutes(minutes);
      await provider.purgeExpired(minutes);
      if (mounted) setState(() => _clipboardExpiryMinutes = minutes);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update clipboard timeout: $error')),
      );
    }
  }

  Future<void> _refreshKeyboardStatus() async {
    try {
      final enabled = await KeyboardPlatform.isKeyboardEnabled();
      if (!mounted) return;
      setState(() {
        _keyboardEnabled = enabled;
      });
    } catch (error, stackTrace) {
      debugPrint('[Home] Failed to refresh keyboard status: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _openKeyboardSettings() async {
    await KeyboardPlatform.openKeyboardSettings();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await _refreshKeyboardStatus();
  }

  Future<void> _openKeyboardPicker() async {
    await KeyboardPlatform.openInputMethodPicker();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await _refreshKeyboardStatus();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<KeyboardThemeProvider>();
    final currentTheme = themeProvider.currentTheme;

    return Scaffold(
      backgroundColor: const Color(0xFF0C0C18),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0C0C18), Color(0xFF151530)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
            children: [
              _buildHeader(currentTheme),
              const SizedBox(height: 14),
              _buildStatusCard(currentTheme),
              const SizedBox(height: 14),
              _buildFeatureRail(currentTheme),
              const SizedBox(height: 14),
              _buildPreviewCard(currentTheme),
              const SizedBox(height: 14),
              _buildPreferencesCard(currentTheme),
              const SizedBox(height: 14),
              _buildThemeCard(themeProvider),
              const SizedBox(height: 14),
              _buildClipboardCard(context, currentTheme),
              const SizedBox(height: 14),
              _buildAboutCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(KeyboardThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF242044), Color(0xFF15152B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.accentColor.withAlpha(50)),
        boxShadow: [
          BoxShadow(
            color: theme.accentColor.withAlpha(18),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLogo(),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keyboard',
                  style: TextStyle(
                    color: theme.keyText,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Fast, private typing that feels like home.',
                  style: TextStyle(
                    color: theme.keyText.withAlpha(160),
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 10),
                _buildVersionBadge(theme),
              ],
            ),
          ),
          _buildStatusChip(),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8A65FF), Color(0xFF3D8CFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6E5BFF).withAlpha(55),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: const Center(
        child: Text(
          'Z',
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  Widget _buildVersionBadge(KeyboardThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.accentColor.withAlpha(30),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        'v0.96 Beta',
        style: TextStyle(
          color: theme.accentColor,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
        ),
      ),
    );
  }

  Widget _buildStatusChip() {
    final color = _keyboardEnabled
        ? const Color(0xFF5EE89A)
        : const Color(0xFFFFB45C);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withAlpha(70)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _keyboardEnabled ? Icons.check_circle : Icons.circle_outlined,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            _keyboardEnabled ? 'ON' : 'OFF',
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureRail(KeyboardThemeData theme) {
    final features = [
      (Icons.auto_awesome, 'On-device AI', 'Private predictions'),
      (Icons.gesture, 'Glide typing', 'Swipe to write'),
      (Icons.content_paste, 'Clipboard', 'Always within reach'),
    ];
    return SizedBox(
      height: 92,
      child: Row(
        children: features
            .map(
              (feature) => Expanded(
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF111126),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: theme.accentColor.withAlpha(28)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(feature.$1, size: 19, color: theme.accentColor),
                      const Spacer(),
                      Text(
                        feature.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.keyText,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        feature.$3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.keyText.withAlpha(105),
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildStatusCard(KeyboardThemeData theme) {
    final ready = _keyboardEnabled;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF111126),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: ready
                      ? const Color(0xFF5EE89A)
                      : const Color(0xFFFFB45C),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                ready ? 'READY TO TYPE' : 'TWO-MINUTE SETUP',
                style: TextStyle(
                  color: theme.keyText.withAlpha(155),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            ready
                ? 'Keyboard is enabled on this device.'
                : 'Enable Keyboard, then choose it from the keyboard picker.',
            style: TextStyle(
              color: theme.keyText,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _setupStep('1', 'Enable', ready, theme),
              _setupConnector(ready, theme),
              _setupStep('2', 'Choose', ready, theme),
              _setupConnector(ready, theme),
              _setupStep('3', 'Type', ready, theme),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  ready ? 'Choose Keyboard' : 'Enable Keyboard',
                  ready ? Icons.swap_horiz : Icons.keyboard,
                  ready ? _openKeyboardPicker : _openKeyboardSettings,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _actionBtn(
                  'System settings',
                  Icons.tune,
                  _openKeyboardSettings,
                  outlined: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _setupStep(
    String number,
    String label,
    bool complete,
    KeyboardThemeData theme,
  ) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: complete ? theme.accentColor : Colors.white.withAlpha(12),
              shape: BoxShape.circle,
              border: Border.all(
                color: complete
                    ? theme.accentColor
                    : Colors.white.withAlpha(30),
              ),
            ),
            child: complete
                ? const Icon(Icons.check, size: 15, color: Colors.white)
                : Text(
                    number,
                    style: TextStyle(
                      color: theme.keyText.withAlpha(170),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: theme.keyText.withAlpha(150),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _setupConnector(bool complete, KeyboardThemeData theme) {
    return Expanded(
      child: Container(
        height: 1,
        color: complete
            ? theme.accentColor.withAlpha(130)
            : Colors.white.withAlpha(22),
      ),
    );
  }

  Widget _actionBtn(
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool outlined = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: outlined
              ? Colors.transparent
              : const Color(0xFF7C4DFF).withAlpha(20),
          borderRadius: BorderRadius.circular(12),
          border: outlined
              ? Border.all(
                  color: const Color(0xFF7C4DFF).withAlpha(40),
                  width: 1.2,
                )
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: outlined
                  ? const Color(0xFF7C4DFF).withAlpha(180)
                  : const Color(0xFF7C4DFF),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: outlined
                    ? const Color(0xFF7C4DFF).withAlpha(180)
                    : const Color(0xFF7C4DFF),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard(KeyboardThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF10102A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(12)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.space_dashboard_outlined,
                size: 15,
                color: theme.keyText.withAlpha(160),
              ),
              const SizedBox(width: 6),
              Text(
                'Try it out',
                style: TextStyle(
                  color: theme.keyText,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  _previewController.text = 'Tap here to try the keyboard...';
                  _previewController.selection = TextSelection.collapsed(
                    offset: _previewController.text.length,
                  );
                },
                child: Text(
                  'Reset',
                  style: TextStyle(
                    color: theme.accentColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _previewController,
            minLines: 2,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
            style: TextStyle(color: theme.keyText, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Type here...',
              hintStyle: TextStyle(color: theme.keyText.withAlpha(80)),
              filled: true,
              fillColor: theme.keyboardBackground.withAlpha(150),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: theme.keyBorder.withAlpha(80)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: theme.accentColor, width: 1.2),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: KeyboardWidget(
              textController: _previewController,
              predictionsEnabled: _predictionEnabled,
              showNumberRow: _showNumberRow,
              vibrateOnPress: _vibrateOnPress,
              soundOnPress: _soundOnPress,
              autoCapitalize: _autoCapitalize,
              popupOnKeyPress: _popupOnKeyPress,
              autocorrectMode: _autocorrectMode,
              oneHandedMode: _oneHandedMode,
              verticalOffset: _verticalOffset,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreferencesCard(KeyboardThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF10102A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(12)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.tune_rounded, 'Preferences', theme),
          const SizedBox(height: 4),
          _prefTile(
            'Vibrate on press',
            'Haptic feedback when typing',
            _vibrateOnPress,
            (v) => _setPref('vibrate_on_press', v),
            theme,
          ),
          _prefTile(
            'Sound on press',
            'Key click sound',
            _soundOnPress,
            (v) => _setPref('sound_on_press', v),
            theme,
          ),
          _prefTile(
            'Auto-capitalization',
            'Capitalize after period and space',
            _autoCapitalize,
            (v) => _setPref('auto_capitalize', v),
            theme,
          ),
          _prefTile(
            'Smart predictions',
            'Next words, learned locally on this device',
            _predictionEnabled,
            (v) => _setPref('prediction_enabled', v),
            theme,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Autocorrect behavior',
                  style: TextStyle(
                    color: theme.keyText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Suggestions only or apply when space is pressed',
                  style: TextStyle(
                    color: theme.keyText.withAlpha(120),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'suggestions',
                      label: Text('Suggestions'),
                    ),
                    ButtonSegment(
                      value: 'apply',
                      label: Text('Apply on space'),
                    ),
                  ],
                  selected: {_autocorrectMode},
                  onSelectionChanged: (selection) =>
                      _setPref('autocorrect_mode', selection.first),
                  showSelectedIcon: false,
                ),
              ],
            ),
          ),
          _prefTile(
            'Key popup',
            'Floating preview above keys',
            _popupOnKeyPress,
            (v) => _setPref('popup_on_key_press', v),
            theme,
          ),
          _prefTile(
            'Number row',
            'Show number keys above QWERTY',
            _showNumberRow,
            (v) => _setPref('show_number_row', v),
            theme,
          ),
          if (_oneHandedMode != "none")
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _actionBtn(
                _oneHandedMode == "left"
                    ? 'Switch to right hand'
                    : 'Switch to left hand',
                Icons.swap_horiz,
                () => _setPref(
                  'one_handed_mode',
                  _oneHandedMode == "left" ? "right" : "left",
                ),
                outlined: true,
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionHeader(IconData icon, String title, KeyboardThemeData theme) {
    return Row(
      children: [
        Icon(icon, size: 15, color: theme.keyText.withAlpha(160)),
        const SizedBox(width: 7),
        Text(
          title,
          style: TextStyle(
            color: theme.keyText,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _prefTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
    KeyboardThemeData theme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: theme.keyText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: theme.keyText.withAlpha(120),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: theme.accentColor,
            activeTrackColor: theme.accentColor.withAlpha(60),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeCard(KeyboardThemeProvider themeProvider) {
    final currentTheme = themeProvider.currentTheme;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF10102A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(12)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.palette_outlined,
                size: 15,
                color: currentTheme.keyText.withAlpha(160),
              ),
              const SizedBox(width: 7),
              Text(
                'Theme',
                style: TextStyle(
                  color: currentTheme.keyText,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                currentTheme.name,
                style: TextStyle(
                  color: currentTheme.accentColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: themeProvider.availableThemes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final theme = themeProvider.availableThemes[index];
                return ThemePreviewTile(
                  theme: theme,
                  isSelected: theme.id == themeProvider.currentTheme.id,
                  onTap: () => themeProvider.setTheme(theme.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClipboardCard(BuildContext context, KeyboardThemeData theme) {
    final clipboard = context.watch<ClipboardProvider>();
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF10102A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(12)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.content_paste_outlined, 'Clipboard', theme),
          const SizedBox(height: 6),
          FutureBuilder<bool>(
            future: context.read<ClipboardService>().isEnabled,
            builder: (context, snapshot) {
              final enabled = snapshot.data ?? true;
              return SwitchListTile.adaptive(
                value: enabled,
                onChanged: (v) async {
                  try {
                    await context.read<ClipboardService>().setEnabled(v);
                    if (mounted) setState(() {});
                  } catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Could not update clipboard: $error'),
                      ),
                    );
                  }
                },
                title: Text(
                  'Auto-save',
                  style: TextStyle(
                    color: theme.keyText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Save copied text automatically',
                  style: TextStyle(
                    color: theme.keyText.withAlpha(120),
                    fontSize: 12,
                  ),
                ),
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeThumbColor: theme.accentColor,
              );
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.timer_outlined,
              size: 19,
              color: theme.keyText.withAlpha(180),
            ),
            title: Text(
              'Clipboard timeout',
              style: TextStyle(
                color: theme.keyText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              'Unpinned clips: ${clipboardExpiryLabel(_clipboardExpiryMinutes)}',
              style: TextStyle(
                color: theme.keyText.withAlpha(120),
                fontSize: 12,
              ),
            ),
            trailing: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: clipboardExpiryOptions.contains(_clipboardExpiryMinutes)
                    ? _clipboardExpiryMinutes
                    : ClipboardService.defaultExpiryMinutes,
                items: [
                  ..._clipboardExpiryChoices().map(
                    (minutes) => DropdownMenuItem<int>(
                      value: minutes,
                      child: Text(
                        minutes == -1
                            ? 'Custom…'
                            : clipboardExpiryLabel(minutes),
                      ),
                    ),
                  ),
                ],
                onChanged: (value) {
                  if (value == -1) {
                    unawaited(_showCustomClipboardExpiry());
                  } else if (value != null) {
                    unawaited(_setClipboardExpiry(value));
                  }
                },
              ),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.delete_sweep_outlined,
              size: 19,
              color: theme.keyText.withAlpha(180),
            ),
            title: Text(
              'Clear history',
              style: TextStyle(
                color: theme.keyText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${clipboard.items.length} items',
              style: TextStyle(
                color: theme.keyText.withAlpha(120),
                fontSize: 12,
              ),
            ),
            trailing: Icon(
              Icons.chevron_right,
              size: 19,
              color: theme.keyText.withAlpha(100),
            ),
            onTap: () {
              unawaited(
                showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: const Color(0xFF161630),
                    title: const Text('Clear history?'),
                    content: const Text('Pinned items will be kept.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          unawaited(clipboard.clearHistory());
                          Navigator.pop(ctx);
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (_showClipboard)
            SizedBox(
              height: 230,
              child: ClipBoardPanel(
                items: clipboard.items,
                onTap: (item) async {
                  final clipboardService = context.read<ClipboardService>();
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await clipboardService.copyToClipboard(item.text);
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Copied to clipboard')),
                    );
                  } catch (error) {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      SnackBar(content: Text('Could not copy item: $error')),
                    );
                  }
                },
                onPin: (item) => clipboard.togglePin(item),
                onFavorite: (item) => clipboard.toggleFavorite(item),
                onDelete: (item) => clipboard.deleteItem(item),
                onClear: () => clipboard.clearHistory(),
                onSearch: (query) => clipboard.setSearch(query),
                searchQuery: clipboard.searchQuery,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF10102A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(12)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            Icons.info_outline,
            'About',
            context.read<KeyboardThemeProvider>().currentTheme,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildLogo(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Keyboard',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C4DFF).withAlpha(25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'v0.96 Beta',
                        style: TextStyle(
                          color: Color(0xFF7C4DFF),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '2026',
                style: TextStyle(
                  color: Colors.white.withAlpha(100),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'A lightweight, customizable keyboard with clipboard manager, glide typing, emoji picker, and 10 themes. Built on Android\'s native InputMethodService.',
            style: TextStyle(
              color: Colors.white.withAlpha(130),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
