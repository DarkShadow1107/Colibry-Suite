import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/clipboard_item.dart';
import '../../providers/clipboard_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/clipboard_service.dart';
import '../../services/keyboard_platform.dart';
import '../widgets/clipboard_panel.dart';
import '../widgets/keyboard_widget.dart';
import '../widgets/theme_preview.dart';

class ControlCenterScreen extends StatefulWidget {
  const ControlCenterScreen({super.key});

  @override
  State<ControlCenterScreen> createState() => _ControlCenterScreenState();
}

class _ControlCenterScreenState extends State<ControlCenterScreen>
    with WidgetsBindingObserver {
  final _previewController = TextEditingController();

  bool _enabled = false;
  bool _overlayAllowed = false;
  bool _overlayPromptScheduled = false;
  bool _vibrate = true;
  bool _sound = false;
  bool _autoCapitalize = true;
  bool _popup = true;
  bool _numberRow = true;
  bool _predictions = true;
  String _autocorrectMode = 'apply';
  int _clipboardExpiryMinutes = ClipboardService.defaultExpiryMinutes;
  bool _showClipboard = false;
  String _oneHandedMode = 'none';
  int _verticalOffset = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _previewController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refreshStatus());
  }

  int _snapVerticalOffset(num value) =>
      ((value.toInt().clamp(0, 160) / 5).round() * 5).clamp(0, 160).toInt();

  Future<void> _load() async {
    try {
      final results = await Future.wait<Object>([
        KeyboardPlatform.getAllPreferences(),
        KeyboardPlatform.isKeyboardEnabled(),
        KeyboardPlatform.canDrawOverlays(),
        context.read<ClipboardService>().expiryMinutes,
      ]);
      if (!mounted) return;
      final prefs = results[0] as Map<String, dynamic>;
      setState(() {
        _enabled = results[1] as bool;
        _overlayAllowed = results[2] as bool;
        _clipboardExpiryMinutes = (results[3] as int).clamp(0, 10080).toInt();
        _vibrate = prefs['vibrate_on_press'] as bool? ?? true;
        _sound = prefs['sound_on_press'] as bool? ?? false;
        _autoCapitalize = prefs['auto_capitalize'] as bool? ?? true;
        _popup = prefs['popup_on_key_press'] as bool? ?? true;
        _numberRow = prefs['show_number_row'] as bool? ?? true;
        _predictions = prefs['prediction_enabled'] as bool? ?? true;
        _autocorrectMode = prefs['autocorrect_mode'] == 'suggestions'
            ? 'suggestions'
            : 'apply';
        _oneHandedMode = prefs['one_handed_mode'] as String? ?? 'none';
        _verticalOffset = _snapVerticalOffset(
          (prefs['keyboard_vertical_offset'] as num?) ?? 0,
        );
      });
      final promptShown = prefs['overlay_prompt_shown'] as bool? ?? false;
      if (!promptShown && !_overlayAllowed && !_overlayPromptScheduled) {
        _overlayPromptScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_showOverlayExplanation());
        });
      }
    } catch (error, stackTrace) {
      debugPrint('[ControlCenter] Failed to load settings: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _refreshStatus() async {
    try {
      final results = await Future.wait([
        KeyboardPlatform.isKeyboardEnabled(),
        KeyboardPlatform.canDrawOverlays(),
      ]);
      if (!mounted) return;
      setState(() {
        _enabled = results[0];
        _overlayAllowed = results[1];
      });
    } catch (error, stackTrace) {
      debugPrint('[ControlCenter] Failed to refresh status: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _showOverlayExplanation() async {
    final allow =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(Icons.picture_in_picture_alt_rounded),
            title: const Text('Display over other apps'),
            content: const Text(
              'Android manages this as Special app access. It is optional for '
              'the normal keyboard, and enables the floating shortcut.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Not now'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Open settings'),
              ),
            ],
          ),
        ) ??
        false;
    await KeyboardPlatform.setPreference('overlay_prompt_shown', true);
    if (allow) await _requestOverlayPermission();
  }

  Future<void> _requestOverlayPermission() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final opened = await KeyboardPlatform.openOverlaySettings();
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Android overlay settings are unavailable.'),
        ),
      );
    }
  }

  Future<void> _enableOrChoose() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_enabled) {
      await KeyboardPlatform.openInputMethodPicker();
    } else {
      await KeyboardPlatform.openKeyboardSettings();
    }
  }

  Future<void> _copyClipboardItem(ClipboardItem item) async {
    try {
      await context.read<ClipboardService>().copyToClipboard(item.text);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Copied to clipboard')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not copy item: $error')));
    }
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

  Future<void> _setPreference(String key, Object value) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await KeyboardPlatform.setPreference(key, value);
    if (!mounted) return;
    setState(() {
      switch (key) {
        case 'vibrate_on_press':
          _vibrate = value as bool;
        case 'sound_on_press':
          _sound = value as bool;
        case 'auto_capitalize':
          _autoCapitalize = value as bool;
        case 'popup_on_key_press':
          _popup = value as bool;
        case 'show_number_row':
          _numberRow = value as bool;
        case 'prediction_enabled':
          _predictions = value as bool;
        case 'autocorrect_mode':
          _autocorrectMode = value as String;
        case 'one_handed_mode':
          _oneHandedMode = value as String;
        case 'keyboard_vertical_offset':
          _verticalOffset = _snapVerticalOffset(value as num);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final themeProvider = context.watch<KeyboardThemeProvider>();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Row(
          children: [
            _ZenithMark(size: 38),
            SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Keyboard'),
                Text(
                  'Control center',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Icon(
              _enabled
                  ? Icons.check_circle_rounded
                  : Icons.error_outline_rounded,
              color: _enabled ? colors.primary : colors.tertiary,
            ),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            _setupCard(colors),
            const SizedBox(height: 24),
            const _SectionHeader(
              title: 'Keyboard preview',
              subtitle:
                  'The same layout, theme, rows, and key feedback as the IME',
            ),
            const SizedBox(height: 10),
            _preview(themeProvider),
            const SizedBox(height: 24),
            const _SectionHeader(
              title: 'Emoji',
              subtitle: 'Device-native artwork with fast, familiar navigation',
            ),
            const SizedBox(height: 10),
            _emojiCard(),
            const SizedBox(height: 24),
            const _SectionHeader(
              title: 'Typing',
              subtitle: 'Prediction, correction, and key feedback',
            ),
            const SizedBox(height: 10),
            _typingCard(),
            const SizedBox(height: 12),
            _languageAndOverlayCard(),
            const SizedBox(height: 24),
            const _SectionHeader(
              title: 'Themes',
              subtitle: 'Applied directly to the preview and Android keyboard',
            ),
            const SizedBox(height: 10),
            _themesCard(themeProvider),
            const SizedBox(height: 24),
            const _SectionHeader(
              title: 'Clipboard',
              subtitle: 'Private snippets saved on this device',
            ),
            const SizedBox(height: 10),
            _clipboardCard(),
            const SizedBox(height: 16),
            _privacyCard(),
          ],
        ),
      ),
    );
  }

  Widget _setupCard(ColorScheme colors) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _enabled ? 'Ready to type' : 'Finish keyboard setup',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              _enabled
                  ? 'Keyboard is enabled. Open the keyboard picker to make it active.'
                  : 'Android requires you to enable every third-party keyboard manually.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _SetupStep(
                    number: 1,
                    label: 'Enable',
                    complete: _enabled,
                  ),
                ),
                Container(width: 28, height: 1, color: colors.outlineVariant),
                const Expanded(
                  child: _SetupStep(
                    number: 2,
                    label: 'Choose',
                    complete: false,
                  ),
                ),
                Container(width: 28, height: 1, color: colors.outlineVariant),
                const Expanded(
                  child: _SetupStep(number: 3, label: 'Type', complete: false),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _enableOrChoose,
                icon: Icon(
                  _enabled ? Icons.keyboard_rounded : Icons.settings_rounded,
                ),
                label: Text(
                  _enabled
                      ? 'Choose Keyboard'
                      : 'Open keyboard settings',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(KeyboardThemeProvider provider) {
    final keyboardTheme = provider.currentTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _previewController,
                    readOnly: true,
                    showCursor: true,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Tap the keys below to preview typing',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Clear preview',
                  onPressed: _previewController.clear,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: keyboardTheme.keyBorder)),
            ),
            child: KeyboardWidget(
              textController: _previewController,
              predictionsEnabled: _predictions,
              showNumberRow: _numberRow,
              vibrateOnPress: _vibrate,
              soundOnPress: _sound,
              autoCapitalize: _autoCapitalize,
              popupOnKeyPress: _popup,
              autocorrectMode: _autocorrectMode,
              oneHandedMode: _oneHandedMode,
              verticalOffset: _verticalOffset,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emojiCard() {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.emoji_emotions_rounded,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Phone emoji style',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Keyboard uses Android’s native emoji picker and font, so emoji match the device and stay current.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  avatar: Icon(Icons.grid_view_rounded, size: 16),
                  label: Text('8 per row'),
                ),
                Chip(
                  avatar: Icon(Icons.history_rounded, size: 16),
                  label: Text('4 recent rows'),
                ),
                Chip(
                  avatar: Icon(Icons.phone_android_rounded, size: 16),
                  label: Text('Device native'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _typingCard() {
    return _SettingsCard(
      children: [
        _SettingTile.toggle(
          icon: Icons.auto_awesome_rounded,
          title: 'Predictions and autocorrect',
          subtitle: _autocorrectMode == 'apply'
              ? 'Three word candidates; corrections apply on space'
              : 'Three word candidates; corrections stay suggestions',
          value: _predictions,
          onChanged: (value) => _setPreference('prediction_enabled', value),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Autocorrect behavior',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose whether corrections wait for your tap or apply when you press space.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'suggestions',
                    label: Text('Suggestions only'),
                  ),
                  ButtonSegment(value: 'apply', label: Text('Apply on space')),
                ],
                selected: {_autocorrectMode},
                onSelectionChanged: (selection) =>
                    _setPreference('autocorrect_mode', selection.first),
                showSelectedIcon: false,
              ),
            ],
          ),
        ),
        _SettingTile.toggle(
          icon: Icons.looks_one_rounded,
          title: 'Number row',
          subtitle: 'Keep 1–0 above QWERTY',
          value: _numberRow,
          onChanged: (value) => _setPreference('show_number_row', value),
        ),
        _SettingTile.toggle(
          icon: Icons.vibration_rounded,
          title: 'Haptic feedback',
          subtitle: 'Short Android keyboard tap feedback',
          value: _vibrate,
          onChanged: (value) => _setPreference('vibrate_on_press', value),
        ),
        _SettingTile.toggle(
          icon: Icons.volume_up_rounded,
          title: 'Key sounds',
          subtitle: 'Use the system keyboard click sound',
          value: _sound,
          onChanged: (value) => _setPreference('sound_on_press', value),
        ),
        _SettingTile.toggle(
          icon: Icons.text_fields_rounded,
          title: 'Auto-capitalization',
          subtitle: 'Capitalize at the start of sentences',
          value: _autoCapitalize,
          onChanged: (value) => _setPreference('auto_capitalize', value),
        ),
        _SettingTile.toggle(
          icon: Icons.open_in_new_rounded,
          title: 'Key popups',
          subtitle: 'Show the pressed character above its key',
          value: _popup,
          onChanged: (value) => _setPreference('popup_on_key_press', value),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.vertical_align_top_rounded, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Keyboard position',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    _verticalOffset == 0
                        ? '35dp baseline'
                        : '${35 + _verticalOffset}dp baseline',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _verticalOffset.toDouble(),
                min: 0,
                max: 160,
                divisions: 32,
                label: _verticalOffset == 0
                    ? '35dp baseline'
                    : '${35 + _verticalOffset}dp baseline',
                onChanged: (value) {
                  setState(() => _verticalOffset = (value / 5).round() * 5);
                },
                onChangeEnd: (value) => unawaited(
                  _setPreference(
                    'keyboard_vertical_offset',
                    (value / 5).round() * 5,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'none', label: Text('Full')),
              ButtonSegment(value: 'left', label: Text('Left')),
              ButtonSegment(value: 'right', label: Text('Right')),
            ],
            selected: {_oneHandedMode},
            onSelectionChanged: (selection) =>
                _setPreference('one_handed_mode', selection.first),
            showSelectedIcon: false,
          ),
        ),
      ],
    );
  }

  Widget _languageAndOverlayCard() {
    return _SettingsCard(
      children: [
        _SettingTile.action(
          icon: Icons.language_rounded,
          title: 'Languages',
          subtitle: 'English (US) and Romanian',
          actionLabel: 'Manage',
          onPressed: KeyboardPlatform.openLanguageSettings,
        ),
        _SettingTile.action(
          icon: Icons.picture_in_picture_alt_rounded,
          title: 'Display over other apps',
          subtitle: _overlayAllowed
              ? 'Allowed for the optional floating shortcut'
              : 'Special app access is not allowed',
          actionLabel: _overlayAllowed ? 'Allowed' : 'Allow',
          onPressed: _overlayAllowed
              ? _refreshStatus
              : _requestOverlayPermission,
        ),
      ],
    );
  }

  Widget _themesCard(KeyboardThemeProvider provider) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              provider.currentTheme.name,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 118,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 16),
                itemCount: provider.availableThemes.length,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final theme = provider.availableThemes[index];
                  return ThemePreviewTile(
                    theme: theme,
                    isSelected: theme.id == provider.currentTheme.id,
                    onTap: () => unawaited(provider.setTheme(theme.id)),
                  );
                },
              ),
            ),
            SwitchListTile.adaptive(
              contentPadding: const EdgeInsets.only(right: 16),
              title: const Text('Gradient keyboard background'),
              subtitle: const Text('Disable for a flatter, lower-power look.'),
              value: provider.gradientsEnabled,
              onChanged: (value) =>
                  unawaited(provider.setGradientSettings(enabled: value)),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                children: [
                  const Icon(Icons.rotate_right_rounded, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Gradient direction')),
                  Text(
                    '${provider.gradientAngle.round()}°',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Slider(
                value: provider.gradientAngle,
                min: 0,
                max: 360,
                divisions: 36,
                label: '${provider.gradientAngle.round()}°',
                onChanged: provider.gradientsEnabled
                    ? (value) =>
                          unawaited(provider.setGradientSettings(angle: value))
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clipboardCard() {
    final provider = context.watch<ClipboardProvider>();
    return Card(
      child: Column(
        children: [
          _SettingTile.action(
            icon: Icons.content_paste_rounded,
            title: 'Clipboard history',
            subtitle: '${provider.items.length} saved items',
            actionLabel: _showClipboard ? 'Close' : 'Open',
            onPressed: () => setState(() => _showClipboard = !_showClipboard),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const Icon(Icons.timer_outlined),
            title: const Text('Clipboard timeout'),
            subtitle: const Text(
              'Unpinned clips are removed automatically; pinned clips stay.',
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
          if (_showClipboard)
            SizedBox(
              height: 280,
              child: ClipBoardPanel(
                items: provider.items,
                onTap: _copyClipboardItem,
                onPin: provider.togglePin,
                onFavorite: provider.toggleFavorite,
                onDelete: provider.deleteItem,
                onClear: provider.clearHistory,
                onSearch: provider.setSearch,
                searchQuery: provider.searchQuery,
              ),
            ),
        ],
      ),
    );
  }

  Widget _privacyCard() {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.secondaryContainer,
      child: ListTile(
        leading: Icon(
          Icons.shield_outlined,
          color: colors.onSecondaryContainer,
        ),
        title: const Text('Private by design'),
        subtitle: const Text(
          'Prediction history stays on this device and suggestions are hidden in password fields.',
        ),
      ),
    );
  }
}

class _ZenithMark extends StatelessWidget {
  const _ZenithMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      borderRadius: BorderRadius.circular(size * 0.3),
    ),
    child: Icon(
      Icons.keyboard_rounded,
      size: size * 0.55,
      color: Theme.of(context).colorScheme.onPrimary,
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

class _SetupStep extends StatelessWidget {
  const _SetupStep({
    required this.number,
    required this.label,
    required this.complete,
  });

  final int number;
  final String label;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: complete
              ? colors.primary
              : colors.surfaceContainerHighest,
          foregroundColor: complete
              ? colors.onPrimary
              : colors.onSurfaceVariant,
          child: complete
              ? const Icon(Icons.check_rounded, size: 18)
              : Text('$number'),
        ),
        const SizedBox(height: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var index = 0; index < children.length; index++) ...[
          children[index],
          if (index != children.length - 1)
            const Divider(height: 1, indent: 64),
        ],
      ],
    ),
  );
}

class _SettingTile extends StatelessWidget {
  const _SettingTile._({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.value,
    this.onChanged,
    this.actionLabel,
    this.onPressed,
  });

  factory _SettingTile.toggle({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => _SettingTile._(
    icon: icon,
    title: title,
    subtitle: subtitle,
    value: value,
    onChanged: onChanged,
  );

  factory _SettingTile.action({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onPressed,
  }) => _SettingTile._(
    icon: icon,
    title: title,
    subtitle: subtitle,
    actionLabel: actionLabel,
    onPressed: onPressed,
  );

  final IconData icon;
  final String title;
  final String subtitle;
  final bool? value;
  final ValueChanged<bool>? onChanged;
  final String? actionLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: colors.onPrimaryContainer, size: 21),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: value != null
          ? Switch.adaptive(value: value!, onChanged: onChanged)
          : TextButton(onPressed: onPressed, child: Text(actionLabel!)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}
