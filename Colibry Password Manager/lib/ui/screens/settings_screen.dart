import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../../providers/vault_controller.dart';
import '../widgets/vault_ui.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final vault = context.watch<VaultController>();
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                wide ? 34 : 20,
                24,
                wide ? 34 : 20,
                32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Eyebrow('control room'),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Settings',
                          style: GlassTextStyles.titleLarge.copyWith(
                            fontSize: 30,
                          ),
                        ),
                      ),
                      QuietButton(
                        label: 'Lock vault',
                        icon: LucideIcons.lock,
                        onPressed: vault.lock,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Choose how Password Manager protects and displays your vault.',
                    style: GlassTextStyles.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  _VaultProfileCard(theme: theme, vault: vault),
                  const SizedBox(height: 18),
                  _SettingsSection(
                    title: 'Security',
                    icon: LucideIcons.shieldCheck,
                    children: [
                      _SettingTile(
                        icon: LucideIcons.fingerprint,
                        title: 'Device verification (beta)',
                        subtitle:
                            'Remember your biometric preference; password remains the vault key',
                        trailing: Switch(
                          value: vault.biometricPreference,
                          onChanged: (value) =>
                              vault.setBiometricPreference(value),
                          activeColor: theme.secondary,
                        ),
                      ),
                      _SettingTile(
                        icon: LucideIcons.timer,
                        title: 'Auto-lock',
                        subtitle: 'Lock the vault after being away',
                        trailing: DropdownButton<int>(
                          value: vault.autoLockMinutes,
                          underline: const SizedBox.shrink(),
                          dropdownColor: theme.backgroundCard,
                          items: const [1, 5, 15, 30]
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text('${value}m'),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) vault.setAutoLockMinutes(value);
                          },
                        ),
                      ),
                      _SettingTile(
                        icon: LucideIcons.eyeOff,
                        title: 'Privacy mode',
                        subtitle: 'Keep secrets masked until you reveal them',
                        trailing: Switch(
                          value: vault.privacyMode,
                          onChanged: (value) => vault.setPrivacyMode(value),
                          activeColor: theme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: 'Appearance',
                    icon: LucideIcons.palette,
                    children: [
                      _SettingTile(
                        icon: LucideIcons.palette,
                        title: 'Suite theme',
                        subtitle:
                            context.watch<ThemeController>().themeNames[context
                                .watch<ThemeController>()
                                .themeIndex],
                        trailing: const Icon(
                          LucideIcons.chevronRight,
                          size: 17,
                        ),
                        onTap: () => showZenithThemeSheet(context),
                      ),
                      _SettingTile(
                        icon: LucideIcons.sparkles,
                        title: 'Reduce motion',
                        subtitle:
                            'Use calmer transitions and background movement',
                        trailing: Switch(
                          value: context.watch<ThemeController>().reduceMotion,
                          onChanged: (value) => context
                              .read<ThemeController>()
                              .setReduceMotion(value),
                          activeColor: theme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: 'Data & recovery',
                    icon: LucideIcons.database,
                    children: [
                      _SettingTile(
                        icon: LucideIcons.download,
                        title: 'Encrypted backup',
                        subtitle: 'Export an encrypted copy for safekeeping',
                        trailing: const Icon(
                          LucideIcons.arrowUpRight,
                          size: 17,
                        ),
                        onTap: () => _showBackupInfo(context),
                      ),
                      _SettingTile(
                        icon: LucideIcons.upload,
                        title: 'Import from another manager',
                        subtitle: 'Bitwarden, Google, CSV, or JSON',
                        trailing: const Icon(
                          LucideIcons.chevronRight,
                          size: 17,
                        ),
                        onTap: () => _showImportInfo(context),
                      ),
                      _SettingTile(
                        icon: LucideIcons.trash2,
                        title: 'Delete vault',
                        subtitle: 'Permanently remove this device vault',
                        destructive: true,
                        trailing: const Icon(
                          LucideIcons.chevronRight,
                          size: 17,
                        ),
                        onTap: () => _confirmDelete(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: 'Help & legal',
                    icon: LucideIcons.lifeBuoy,
                    children: [
                      _SettingTile(
                        icon: LucideIcons.messageCircle,
                        title: 'Help & Feedback',
                        subtitle:
                            'Get help with Password Manager or report an issue',
                        trailing: const Icon(
                          LucideIcons.chevronRight,
                          size: 17,
                        ),
                        onTap: () => ZenithSupportSheet.show(
                          context,
                          profile: ZenithSupportProfiles.vault,
                        ),
                      ),
                      _SettingTile(
                        icon: LucideIcons.shield,
                        title: 'Privacy Policy',
                        subtitle: 'Encrypted local vault storage and choices',
                        trailing: const Icon(
                          LucideIcons.chevronRight,
                          size: 17,
                        ),
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const ZenithLegalDocumentScreen(
                              profile: ZenithSupportProfiles.vault,
                              document: ZenithLegalDocument.privacy,
                            ),
                          ),
                        ),
                      ),
                      _SettingTile(
                        icon: LucideIcons.fileText,
                        title: 'Terms of Use',
                        subtitle:
                            'Master password, backup, and security limits',
                        trailing: const Icon(
                          LucideIcons.chevronRight,
                          size: 17,
                        ),
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const ZenithLegalDocumentScreen(
                              profile: ZenithSupportProfiles.vault,
                              document: ZenithLegalDocument.terms,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.shieldCheck,
                        size: 14,
                        color: theme.secondary,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Password Manager · 0.95 Beta · local-first by design',
                        style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showBackupInfo(BuildContext context) {
    final theme = context.read<ThemeController>().theme;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        title: const Text('Encrypted backup'),
        content: const Text(
          'Backups are encrypted with your master password. Store the backup and password separately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showImportInfo(BuildContext context) {
    final theme = context.read<ThemeController>().theme;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        title: const Text('Import safely'),
        content: const Text(
          'Import flows are staged for the next beta. Your existing vault stays untouched until you review the imported items.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final theme = context.read<ThemeController>().theme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        title: const Text('Delete this vault?'),
        content: const Text(
          'This removes the encrypted vault from this device. This action cannot be undone unless you have a backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Delete vault',
              style: TextStyle(color: theme.tertiary),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<VaultController>().deleteVault();
    }
  }
}

class _VaultProfileCard extends StatelessWidget {
  final ZenithThemeColors theme;
  final VaultController vault;

  const _VaultProfileCard({required this.theme, required this.vault});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.primary.withValues(alpha: 0.25),
            theme.secondary.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.secondary.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          VaultMark(color: theme.secondary, size: 48),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vault.isDemoVault ? 'Starter vault' : 'Personal vault',
                  style: GlassTextStyles.titleSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  'Stored securely on this device',
                  style: GlassTextStyles.bodySmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const StatusDot(color: Colors.greenAccent, size: 6),
                    const SizedBox(width: 6),
                    Text(
                      'Encrypted and unlocked',
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: Colors.greenAccent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(
            LucideIcons.moreHorizontal,
            size: 18,
            color: GlassColors.textMuted,
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return VaultPanel(
      padding: const EdgeInsets.fromLTRB(15, 14, 9, 7),
      radius: 19,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: theme.secondary),
              const SizedBox(width: 8),
              Text(
                title.toUpperCase(),
                style: GlassTextStyles.labelLarge.copyWith(
                  color: theme.secondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;
  final bool destructive;

  const _SettingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final color = destructive ? theme.tertiary : theme.secondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: destructive ? color : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(subtitle, style: GlassTextStyles.bodySmall),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}
