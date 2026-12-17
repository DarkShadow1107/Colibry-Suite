import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

void showPrivacyPolicySheet(BuildContext context, ZenithThemeColors theme) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 12),
        Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Icon(LucideIcons.shield, size: 18, color: theme.secondary),
            const SizedBox(width: 8),
            Text('PRIVACY POLICY', style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary, letterSpacing: 1.2)),
          ]),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Audio v0.9 Beta', style: GlassTextStyles.bodyLarge.copyWith(color: theme.secondary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('Last updated: June 2026', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted)),
              const SizedBox(height: 16),
              _policySection(theme, 'Overview', 'Audio is a system-wide audio equalizer for Android. The app does not collect, store, or transmit personal data of any kind. All processing happens locally on your device.'),
              _policySection(theme, 'Audio Data', 'Audio applies audio effects to the device output stream using the Android AudioEffect API. No audio is recorded, uploaded, or shared. The optional spectrum analyzer uses the Android Visualizer API, which only reads the system audio output that is already being played.'),
              _policySection(theme, 'Permissions', '• MODIFY_AUDIO_SETTINGS — required to apply equalizer and audio effects to the system audio stream.\n• RECORD_AUDIO — required only when the spectrum analyzer is enabled (Android 9 and below). On Android 10+ this permission cannot be used to capture other apps’ audio and the spectrum feature is disabled.'),
              _policySection(theme, 'Local Storage', 'The app stores your settings, custom presets, and theme preferences locally using SharedPreferences. This data never leaves your device and can be cleared by uninstalling the app.'),
              _policySection(theme, 'Per-app Routing', 'When enabled, per-app routing routes audio through EQ presets per application. This is purely local configuration and does not transmit any data.'),
              _policySection(theme, 'Third-Party Services', 'Audio does not use any third-party analytics, advertising, or tracking services.'),
              _policySection(theme, 'Children’s Privacy', 'The app is not directed to children under 13 and does not knowingly collect any information from anyone.'),
              _policySection(theme, 'Changes to this Policy', 'Updates to this policy will be reflected in this page within the app and in the project repository.'),
              _policySection(theme, 'Contact', 'For questions or concerns, please open an issue on the project’s GitHub repository.'),
              const SizedBox(height: 12),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.isNothing ? theme.primary : theme.primary,
                foregroundColor: theme.isNothing ? Colors.white : GlassColors.textPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                minimumSize: const Size.fromHeight(44),
              ),
              child: Text('CLOSE', style: GlassTextStyles.bodyMedium.copyWith(color: theme.isNothing ? Colors.white : GlassColors.textPrimary, fontWeight: FontWeight.bold)),
            ),
          ),
        ),
      ]),
    ),
  );
}

Widget _policySection(ZenithThemeColors theme, String title, String body) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title.toUpperCase(), style: GlassTextStyles.labelSmall.copyWith(color: theme.secondary, letterSpacing: 1.0, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text(body, style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textPrimary, height: 1.45)),
    ]),
  );
}
