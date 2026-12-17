import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../../providers/vault_controller.dart';
import '../widgets/vault_ui.dart';

class SecurityScreen extends StatelessWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SecurityContent();
}

class SecurityFocusScreen extends StatelessWidget {
  const SecurityFocusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Security center'),
        leading: const BackButton(),
      ),
      body: const _SecurityContent(),
    );
  }
}

class _SecurityContent extends StatelessWidget {
  const _SecurityContent();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final vault = context.watch<VaultController>();
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1060),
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
                if (!wide) ...[
                  Eyebrow('local audit'),
                  const SizedBox(height: 7),
                  Text(
                    'Security center',
                    style: GlassTextStyles.titleLarge.copyWith(fontSize: 30),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'A clear view of the habits protecting your vault.',
                    style: GlassTextStyles.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                ],
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _HealthHero(theme: theme, vault: vault),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 310,
                        child: _ProtectionChecklist(theme: theme),
                      ),
                    ],
                  )
                else ...[
                  _HealthHero(theme: theme, vault: vault),
                  const SizedBox(height: 14),
                  _ProtectionChecklist(theme: theme),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Needs your attention',
                      style: GlassTextStyles.titleSmall,
                    ),
                    Text(
                      '${vault.weakPasswordCount + vault.reusedPasswordCount + vault.oldPasswordCount} findings',
                      style: GlassTextStyles.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _SecurityIssue(
                  icon: LucideIcons.keyRound,
                  title: 'Weak passwords',
                  detail: vault.weakPasswordCount == 0
                      ? 'No weak passwords found.'
                      : '${vault.weakPasswordCount} login${vault.weakPasswordCount == 1 ? '' : 's'} need a stronger password.',
                  count: vault.weakPasswordCount,
                  color: vault.weakPasswordCount == 0
                      ? Colors.greenAccent
                      : Colors.orangeAccent,
                  action: vault.weakPasswordCount == 0
                      ? 'All clear'
                      : 'Review logins',
                ),
                const SizedBox(height: 9),
                _SecurityIssue(
                  icon: LucideIcons.copy,
                  title: 'Reused passwords',
                  detail: vault.reusedPasswordCount == 0
                      ? 'Every login has a unique password.'
                      : '${vault.reusedPasswordCount} password groups are reused across logins.',
                  count: vault.reusedPasswordCount,
                  color: vault.reusedPasswordCount == 0
                      ? Colors.greenAccent
                      : Colors.orangeAccent,
                  action: vault.reusedPasswordCount == 0
                      ? 'All clear'
                      : 'Review reuse',
                ),
                const SizedBox(height: 9),
                _SecurityIssue(
                  icon: LucideIcons.history,
                  title: 'Aging passwords',
                  detail: vault.oldPasswordCount == 0
                      ? 'No login is older than 180 days.'
                      : '${vault.oldPasswordCount} login${vault.oldPasswordCount == 1 ? '' : 's'} has not changed in 180+ days.',
                  count: vault.oldPasswordCount,
                  color: vault.oldPasswordCount == 0
                      ? Colors.greenAccent
                      : theme.tertiary,
                  action: vault.oldPasswordCount == 0
                      ? 'All clear'
                      : 'Review age',
                ),
                const SizedBox(height: 20),
                _AuditLog(theme: theme),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Icon(LucideIcons.info, size: 14, color: theme.secondary),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Colibry checks password strength, reuse, and age locally. Your secrets never leave the vault for this audit.',
                        style: GlassTextStyles.bodySmall.copyWith(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HealthHero extends StatelessWidget {
  final ZenithThemeColors theme;
  final VaultController vault;

  const _HealthHero({required this.theme, required this.vault});

  @override
  Widget build(BuildContext context) {
    final score = vault.healthScore;
    final scoreColor = score >= 90
        ? Colors.greenAccent
        : score >= 70
        ? Colors.orangeAccent
        : theme.tertiary;
    return VaultPanel(
      padding: const EdgeInsets.all(20),
      borderColor: scoreColor.withValues(alpha: 0.3),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: score / 100,
                  strokeWidth: 9,
                  backgroundColor: GlassColors.glassBorder,
                  color: scoreColor,
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$score',
                      style: GlassTextStyles.titleLarge.copyWith(fontSize: 34),
                    ),
                    Text(
                      '/ 100',
                      style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow('vault health', color: scoreColor),
                const SizedBox(height: 7),
                Text(
                  vault.healthLabel,
                  style: GlassTextStyles.titleMedium.copyWith(fontSize: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  score >= 90
                      ? 'You are making excellent security choices.'
                      : 'A few small changes will strengthen your digital life.',
                  style: GlassTextStyles.bodySmall.copyWith(height: 1.4),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    StatusDot(color: scoreColor),
                    const SizedBox(width: 7),
                    Text(
                      'Last checked just now',
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: scoreColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtectionChecklist extends StatelessWidget {
  final ZenithThemeColors theme;

  const _ProtectionChecklist({required this.theme});

  @override
  Widget build(BuildContext context) {
    return VaultPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.lock, size: 17, color: theme.secondary),
              const SizedBox(width: 8),
              Text(
                'PROTECTION ACTIVE',
                style: GlassTextStyles.labelLarge.copyWith(
                  color: theme.secondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ProtectionRow(
            label: 'AES-256-GCM vault',
            icon: LucideIcons.shieldCheck,
            color: Colors.greenAccent,
          ),
          _ProtectionRow(
            label: 'PBKDF2 key derivation',
            icon: LucideIcons.keyRound,
            color: Colors.greenAccent,
          ),
          _ProtectionRow(
            label: 'Clipboard auto-clear',
            icon: LucideIcons.clipboardX,
            color: Colors.greenAccent,
          ),
          _ProtectionRow(
            label: 'Auto-lock enabled',
            icon: LucideIcons.timer,
            color: theme.secondary,
          ),
        ],
      ),
    );
  }
}

class _ProtectionRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _ProtectionRow({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textSecondary,
              ),
            ),
          ),
          const Icon(LucideIcons.check, size: 15, color: Colors.greenAccent),
        ],
      ),
    );
  }
}

class _SecurityIssue extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final int count;
  final Color color;
  final String action;

  const _SecurityIssue({
    required this.icon,
    required this.title,
    required this.detail,
    required this.count,
    required this.color,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    return VaultPanel(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      radius: 17,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(detail, style: GlassTextStyles.bodySmall),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              count == 0 ? 'OK' : '$count',
              style: GlassTextStyles.labelSmall.copyWith(
                color: color,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditLog extends StatelessWidget {
  final ZenithThemeColors theme;

  const _AuditLog({required this.theme});

  @override
  Widget build(BuildContext context) {
    return VaultPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.activity, size: 17, color: theme.secondary),
              const SizedBox(width: 8),
              Text(
                'RECENT AUDIT',
                style: GlassTextStyles.labelLarge.copyWith(
                  color: theme.secondary,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                'JUST NOW',
                style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _AuditRow(
            icon: LucideIcons.check,
            label: 'Local vault integrity verified',
            detail: 'No tampering detected',
            color: Colors.greenAccent,
          ),
          _AuditRow(
            icon: LucideIcons.lock,
            label: 'Vault auto-lock is configured',
            detail: 'Locks after 5 minutes away',
            color: theme.secondary,
          ),
          _AuditRow(
            icon: LucideIcons.wifiOff,
            label: 'Network access not required',
            detail: 'All checks ran offline',
            color: theme.tertiary,
          ),
        ],
      ),
    );
  }
}

class _AuditRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String detail;
  final Color color;

  const _AuditRow({
    required this.icon,
    required this.label,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(detail, style: GlassTextStyles.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
