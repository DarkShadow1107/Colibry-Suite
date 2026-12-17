import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../../providers/vault_controller.dart';
import '../widgets/vault_ui.dart';

class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key});

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _isUnlocking = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    FocusScope.of(context).unfocus();
    setState(() => _isUnlocking = true);
    await context.read<VaultController>().unlock(_passwordController.text);
    if (mounted) setState(() => _isUnlocking = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final vault = context.watch<VaultController>();
    final attempts = vault.failedUnlockAttempts;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  VaultMark(color: theme.secondary, size: 66),
                  const SizedBox(height: 20),
                  Text(
                    'COLIBRY PASSWORD MANAGER',
                    style: GlassTextStyles.titleMedium.copyWith(
                      letterSpacing: 2.2,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Your vault is locked',
                    style: GlassTextStyles.bodyLarge,
                  ),
                  const SizedBox(height: 30),
                  VaultPanel(
                    borderColor: theme.secondary.withValues(alpha: 0.24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              LucideIcons.lock,
                              size: 17,
                              color: theme.secondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'UNLOCK LOCALLY',
                              style: GlassTextStyles.labelLarge.copyWith(
                                color: theme.secondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          autofocus: true,
                          controller: _passwordController,
                          obscureText: _obscure,
                          onSubmitted: (_) => _unlock(),
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: Colors.white,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Master password',
                            prefixIcon: const Icon(
                              LucideIcons.keyRound,
                              size: 18,
                            ),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                                size: 17,
                              ),
                            ),
                          ),
                        ),
                        if (vault.error != null) ...[
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                LucideIcons.alertTriangle,
                                size: 15,
                                color: Colors.orangeAccent,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  vault.error!,
                                  style: GlassTextStyles.bodySmall.copyWith(
                                    color: Colors.orangeAccent,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 17),
                        SizedBox(
                          width: double.infinity,
                          child: AccentButton(
                            label: _isUnlocking
                                ? 'Decrypting vault…'
                                : 'Unlock vault',
                            icon: _isUnlocking
                                ? LucideIcons.loader
                                : LucideIcons.unlock,
                            onPressed: _isUnlocking ? null : _unlock,
                          ),
                        ),
                        const SizedBox(height: 15),
                        Row(
                          children: [
                            Expanded(
                              child: Divider(color: GlassColors.glassBorder),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Text(
                                'protected by you',
                                style: GlassTextStyles.labelSmall.copyWith(
                                  fontSize: 9,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(color: GlassColors.glassBorder),
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.shieldCheck,
                              size: 15,
                              color: theme.secondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'AES-256-GCM encrypted on this device',
                                style: GlassTextStyles.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (attempts > 0) ...[
                    const SizedBox(height: 14),
                    Text(
                      '$attempts failed unlock ${attempts == 1 ? 'attempt' : 'attempts'}',
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: theme.tertiary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.wifiOff,
                        size: 14,
                        color: GlassColors.textMuted,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Offline by design  ·  v0.95 Beta',
                        style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
                      ),
                    ],
                  ),
                  const SizedBox(height: 19),
                  QuietButton(
                    label: 'Forgot your password?',
                    icon: LucideIcons.info,
                    onPressed: () => _showRecoveryInfo(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showRecoveryInfo(BuildContext context) {
    final theme = context.read<ThemeController>().theme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: VaultPanel(
            color: theme.backgroundCard,
            radius: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No master password reset',
                  style: GlassTextStyles.titleSmall,
                ),
                const SizedBox(height: 9),
                Text(
                  'Colibry cannot recover a master password because it never leaves your device. A secure encrypted backup is the only recovery path.',
                  style: GlassTextStyles.bodyMedium.copyWith(height: 1.4),
                ),
                const SizedBox(height: 16),
                QuietButton(
                  label: 'Close',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
