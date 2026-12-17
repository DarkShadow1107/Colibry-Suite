import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../../providers/vault_controller.dart';
import '../widgets/vault_ui.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _includeSamples = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _createVault() async {
    FocusScope.of(context).unfocus();
    final password = _passwordController.text;
    if (password != _confirmController.text) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(zenithSnackBar('The passwords do not match.'));
      return;
    }
    setState(() => _isSubmitting = true);
    final created = await context.read<VaultController>().createVault(
      masterPassword: password,
      includeSampleItems: _includeSamples,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (!created) {
      final error = context.read<VaultController>().error;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(zenithSnackBar(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final password = _passwordController.text;
    final strength = _passwordStrength(password);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          VaultMark(color: theme.secondary, size: 40),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'COLIBRY PASSWORD MANAGER',
                                style: GlassTextStyles.titleSmall.copyWith(
                                  letterSpacing: 1.8,
                                ),
                              ),
                              Text(
                                '0.95 BETA',
                                style: GlassTextStyles.labelSmall.copyWith(
                                  color: theme.secondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      QuietButton(
                        label: 'Theme',
                        icon: LucideIcons.palette,
                        onPressed: () => showZenithThemeSheet(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 42),
                  Text(
                    'A quiet place\nfor your secrets.',
                    style: GlassTextStyles.titleLarge.copyWith(
                      fontSize: 38,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Your vault stays on this device, encrypted with a master password only you know.',
                    style: GlassTextStyles.bodyLarge.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 26),
                  VaultPanel(
                    borderColor: theme.secondary.withValues(alpha: 0.26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              LucideIcons.shieldCheck,
                              size: 18,
                              color: theme.secondary,
                            ),
                            const SizedBox(width: 9),
                            Text(
                              'CREATE YOUR LOCAL VAULT',
                              style: GlassTextStyles.labelLarge.copyWith(
                                color: theme.secondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          onChanged: (_) => setState(() {}),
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
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? LucideIcons.eye
                                    : LucideIcons.eyeOff,
                                size: 17,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _StrengthMeter(score: strength, color: theme.secondary),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _confirmController,
                          obscureText: _obscureConfirm,
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: Colors.white,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Confirm master password',
                            prefixIcon: const Icon(LucideIcons.lock, size: 18),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscureConfirm = !_obscureConfirm,
                              ),
                              icon: Icon(
                                _obscureConfirm
                                    ? LucideIcons.eye
                                    : LucideIcons.eyeOff,
                                size: 17,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _SecurityChecklist(password: password),
                        const SizedBox(height: 17),
                        InkWell(
                          onTap: () => setState(
                            () => _includeSamples = !_includeSamples,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _includeSamples,
                                  onChanged: (value) => setState(
                                    () => _includeSamples = value ?? false,
                                  ),
                                  activeColor: theme.secondary,
                                  checkColor: theme.background,
                                  side: BorderSide(
                                    color: theme.secondary.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Load a starter vault',
                                        style: GlassTextStyles.bodyMedium
                                            .copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      Text(
                                        'Clearly marked sample items to explore the app',
                                        style: GlassTextStyles.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: AccentButton(
                            label: _isSubmitting
                                ? 'Securing vault…'
                                : 'Create secure vault',
                            icon: _isSubmitting
                                ? LucideIcons.loader
                                : LucideIcons.arrowRight,
                            onPressed: _isSubmitting ? null : _createVault,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.wifiOff,
                        size: 15,
                        color: theme.tertiary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'No account or network is required. Colibry never needs to see your master password.',
                          style: GlassTextStyles.bodySmall.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const ZenithFooter(
                    appName: 'Password Manager',
                    version: '0.95 Beta',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  int _passwordStrength(String value) {
    var score = 0;
    if (value.length >= 12) score++;
    if (value.length >= 16) score++;
    if (value.contains(RegExp(r'[A-Z]'))) score++;
    if (value.contains(RegExp(r'[0-9]'))) score++;
    if (value.contains(RegExp(r'[^A-Za-z0-9]'))) score++;
    return score;
  }
}

class _StrengthMeter extends StatelessWidget {
  final int score;
  final Color color;

  const _StrengthMeter({required this.score, required this.color});

  @override
  Widget build(BuildContext context) {
    final label = score < 2
        ? 'Too short'
        : score < 4
        ? 'Getting stronger'
        : 'Strong master password';
    final meterColor = score < 2
        ? Colors.redAccent
        : score < 4
        ? Colors.orangeAccent
        : color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: List.generate(5, (index) {
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index == 4 ? 0 : 4),
                      decoration: BoxDecoration(
                        color: index < score
                            ? meterColor
                            : GlassColors.glassBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: meterColor,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SecurityChecklist extends StatelessWidget {
  final String password;

  const _SecurityChecklist({required this.password});

  @override
  Widget build(BuildContext context) {
    final checks = [
      ('12+ characters', password.length >= 12),
      (
        'Uppercase + lowercase',
        password.contains(RegExp(r'[A-Z]')) &&
            password.contains(RegExp(r'[a-z]')),
      ),
      ('At least one number', password.contains(RegExp(r'[0-9]'))),
    ];
    return Column(
      children: checks
          .map(
            (check) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    check.$2 ? LucideIcons.check : LucideIcons.circle,
                    size: 14,
                    color: check.$2
                        ? Colors.greenAccent
                        : GlassColors.textMuted,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    check.$1,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: check.$2
                          ? GlassColors.textSecondary
                          : GlassColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
