import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';

import '../../providers/clipboard_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/clipboard_service.dart';
import '../../services/keyboard_platform.dart';
import '../theme/colors.dart';
import '../widgets/theme_preview.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool enabled = false, active = false, clipboardEnabled = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(refresh());
    unawaited(
      context.read<ClipboardService>().isEnabled.then((v) {
        if (mounted) setState(() => clipboardEnabled = v);
      }),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refresh());
    }
  }

  Future<void> refresh() async {
    try {
      final r = await Future.wait([
        KeyboardPlatform.isKeyboardEnabled(),
        KeyboardPlatform.isDefaultKeyboard(),
      ]);
      if (mounted) {
        setState(() {
          enabled = r[0];
          active = r[1];
        });
      }
    } catch (error, stackTrace) {
      debugPrint('[Settings] Failed to refresh keyboard status: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themes = context.watch<KeyboardThemeProvider>();
    final clips = context.watch<ClipboardProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Control center')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _hero(),
          const SizedBox(height: 16),
          _card('Keyboard setup', Icons.keyboard_alt_rounded, [
            _status(
              Icons.verified_rounded,
              'Keyboard enabled',
              enabled
                  ? 'Ready to choose from Android’s keyboard picker.'
                  : 'Enable Keyboard in system settings first.',
              enabled,
              enabled ? pick : settings,
            ),
            const Divider(height: 1),
            _status(
              Icons.check_circle_outline,
              'Active keyboard',
              active
                  ? 'Keyboard is currently selected.'
                  : 'Choose Keyboard in the system picker.',
              active,
              pick,
            ),
          ]),
          const SizedBox(height: 16),
          _card('Typing experience', Icons.auto_awesome_rounded, const [
            _Feature(
              Icons.swipe_rounded,
              'Glide typing',
              'Swipe across letters to enter common offline words.',
            ),
            _Feature(
              Icons.space_bar_rounded,
              'Spacebar shortcuts',
              'Slide to move the cursor. Double-tap after a word to add a period.',
            ),
            _Feature(
              Icons.backspace_outlined,
              'Quick delete',
              'Swipe left on Backspace to delete a word. Tap to undo an autocorrection.',
            ),
            _Feature(
              Icons.emoji_emotions_outlined,
              'Emoji and clipboard',
              'Tap the smiley for emoji or open keyboard tools to paste.',
            ),
            _Feature(
              Icons.language_rounded,
              'English + Romanian',
              'Hold Space to choose a keyboard or language. Slide across Space to move the cursor.',
            ),
            _Feature(
              Icons.password_rounded,
              'Private input',
              'Suggestions are hidden in password fields.',
            ),
          ]),
          const SizedBox(height: 16),
          _card('Clipboard', Icons.content_paste_rounded, [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: clipboardEnabled,
              title: const Text('Save clipboard history'),
              subtitle: const Text('Keep copied snippets in Keyboard.'),
              onChanged: (v) async {
                try {
                  await context.read<ClipboardService>().setEnabled(v);
                  if (mounted) setState(() => clipboardEnabled = v);
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Could not update clipboard: $error'),
                    ),
                  );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Clear clipboard history'),
              subtitle: Text(
                '${clips.items.length} saved items; pinned items stay.',
              ),
              onTap: () => clips.clearHistory(),
            ),
          ]),
          const SizedBox(height: 16),
          _card(
            'Appearance',
            Icons.palette_outlined,
            themes.availableThemes
                .map(
                  (t) => ThemePreviewTile(
                    theme: t,
                    isSelected: t.id == themes.currentTheme.id,
                    onTap: () => themes.setTheme(t.id),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          _card('Good to know', Icons.info_outline_rounded, const [
            _Feature(
              Icons.shield_outlined,
              'Your keyboard choice stays yours',
              'Android does not allow any keyboard app to silently disable Gboard or make itself the default. Use the system picker to choose Keyboard.',
            ),
          ]),
          const SizedBox(height: 16),
          _card('Support', Icons.support_agent_outlined, [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.message_outlined),
              title: const Text('Help & Feedback'),
              subtitle: const Text('Get help with setup, clipboard, or typing'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => ZenithSupportSheet.show(
                context,
                profile: ZenithSupportProfiles.keyboard,
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy Policy'),
              subtitle: const Text(
                'Input method, clipboard, and local suggestions',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const ZenithLegalDocumentScreen(
                    profile: ZenithSupportProfiles.keyboard,
                    document: ZenithLegalDocument.privacy,
                  ),
                ),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.description_outlined),
              title: const Text('Terms of Use'),
              subtitle: const Text('Keyboard and clipboard responsibilities'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const ZenithLegalDocumentScreen(
                    profile: ZenithSupportProfiles.keyboard,
                    document: ZenithLegalDocument.terms,
                  ),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _hero() => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF7954E8), Color(0xFF252144)],
      ),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Keyboard',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          active
              ? 'Keyboard is ready for typing.'
              : 'Set up a calmer, more personal typing space.',
          style: TextStyle(color: Colors.white.withAlpha(210)),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: enabled ? pick : settings,
          icon: Icon(enabled ? Icons.swap_horiz : Icons.settings),
          label: Text(enabled ? 'Choose keyboard' : 'Enable Keyboard'),
        ),
      ],
    ),
  );
  Widget _card(String title, IconData icon, List<Widget> items) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: KeyboardGlassColors.secondary),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...items,
        ],
      ),
    ),
  );
  Widget _status(
    IconData icon,
    String title,
    String sub,
    bool ok,
    VoidCallback action,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      icon,
      color: ok ? KeyboardGlassColors.success : KeyboardGlassColors.warning,
    ),
    title: Text(title),
    subtitle: Text(sub),
    trailing: TextButton(onPressed: action, child: Text(ok ? 'Open' : 'Fix')),
    onTap: action,
  );
  Future<void> settings() => KeyboardPlatform.openKeyboardSettings();
  Future<void> pick() => KeyboardPlatform.openInputMethodPicker();
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: KeyboardGlassColors.textSecondary),
    title: Text(title),
    subtitle: Text(subtitle),
  );
}
