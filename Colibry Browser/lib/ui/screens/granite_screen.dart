import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/settings_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';

/// "For developers" surface for the Granite engine project.
///
/// The current build is stage 0: the engine does not exist yet. Toggling
/// Granite on does nothing dangerous — it just flips a flag, falls back
/// to Gecko, and shows a banner on every page. The settings here are
/// mostly informational and serve as the entry point for the future
/// implementation (see `engines/granite/ENGINE.md`).
class GraniteScreen extends StatelessWidget {
  const GraniteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final theme = context.watch<ThemeController>().currentEffectiveTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.arrowLeft),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Text('Granite engine', style: GlassTextStyles.titleMedium),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: GlassColors.accentPink.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: GlassColors.accentPink
                              .withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      'STAGE 0',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: GlassColors.accentPink,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: GlassColors.accentPink.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: GlassColors.accentPink.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(LucideIcons.alertTriangle,
                        size: 20, color: GlassColors.accentPink),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CRITICAL: NOT FOR PRODUCTION USE',
                            style: GlassTextStyles.labelSmall.copyWith(
                              color: GlassColors.accentPink,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'The Granite engine does not exist yet. '
                            'Enabling it provides no benefit — all pages '
                            'fall back to Gecko. This toggle is for '
                            'developers tracking the project only.',
                            style: GlassTextStyles.bodySmall.copyWith(
                              color: GlassColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const _SectionHeader(
                  title: 'Engine mode', icon: LucideIcons.cpu),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                child: Column(
                  children: [
                    _EngineChoice(
                      value: ZenithConstants.engineModeGecko,
                      icon: LucideIcons.flame,
                      title: 'Gecko (Mozilla)',
                      subtitle:
                          'Default. Best standards support, privacy, and '
                          'stability. Linked from Mozilla GeckoView AAR. '
                          'APK is ~30–50 MB larger than the system '
                          'WebView build.',
                      trailing: 'Recommended',
                      groupValue: settings.engineMode,
                      onChanged: (v) => settings.setEngineMode(v),
                    ),
                    const _Divider(),
                    _EngineChoice(
                      value: ZenithConstants.engineModeGranite,
                      icon: LucideIcons.sparkles,
                      title: 'Granite (in development)',
                      subtitle:
                          'Stage 0. The engine does not exist yet. Toggling '
                          'this on falls back to Gecko and shows a banner '
                          'on every page. For developers and early '
                          'testers following the project.',
                      trailing: 'Stage 0',
                      groupValue: settings.engineMode,
                      onChanged: (v) =>
                          _confirmGraniteSwitch(context, settings, v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const _SectionHeader(
                  title: 'Roadmap', icon: LucideIcons.map),
              const GlassContainer(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StageRow(
                      stage: 0,
                      title: 'Pre-design',
                      done: true,
                      detail:
                          'ENGINE.md plan, directory tree, in-app toggle, '
                          'banner. The engine does not exist yet.',
                    ),
                    _StageRow(
                      stage: 1,
                      title: 'GeckoView primary (in progress)',
                      done: false,
                      detail:
                          'GeckoView AAR linked, Kotlin platform view + '
                          'plugin in place, Dart side GraniteView + '
                          'GraniteController in place, system WebView '
                          'option removed from the picker. Remaining: '
                          'swap BrowserScreen to use GraniteView (the '
                          'browser is the next deliverable).',
                    ),
                    _StageRow(
                      stage: 2,
                      title: 'Non-web surfaces',
                      done: false,
                      detail:
                          'Granite renders zenith://, start screen, '
                          'settings, error page. ~3–6 months.',
                    ),
                    _StageRow(
                      stage: 3,
                      title: 'Real HTML subset',
                      done: false,
                      detail:
                          'html5ever, cssparser, Taffy, WGSL paint, Boa JS. '
                          '~6–12 months.',
                    ),
                    _StageRow(
                      stage: 4,
                      title: 'Meaningful slice',
                      done: false,
                      detail:
                          'Deno-V8, GPU compositor, HTTP/3, 50% WPT pass. '
                          '~12–24 months.',
                    ),
                    _StageRow(
                      stage: 5,
                      title: 'Default engine',
                      done: false,
                      detail:
                          'Granite becomes the default. Gecko remains as '
                          'a fallback.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const _SectionHeader(
                  title: 'What works right now', icon: LucideIcons.check),
              const GlassContainer(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Bullet(
                      ok: true,
                      text:
                          'The plan lives at engines/granite/ENGINE.md. '
                          '30+ steps with time estimates and checkboxes.',
                    ),
                    _Bullet(
                      ok: true,
                      text:
                          'You can flip the toggle above. The app stays '
                          'usable; pages fall back to Gecko.',
                    ),
                    _Bullet(
                      ok: true,
                      text:
                          'A banner appears at the top of every page while '
                          'Granite is enabled, explaining the current '
                          'stage.',
                    ),
                    _Bullet(
                      ok: true,
                      text:
                          'GeckoView AAR is linked into the APK. The '
                          'Kotlin platform view and Flutter plugin '
                          '(`com.colibry.browser.granite.*`) '
                          'are in place. Step 2.3 (swap `BrowserScreen` '
                          'to use `GraniteView`) is the remaining piece '
                          'before Gecko actually renders pages.',
                    ),
                    _Bullet(
                      ok: false,
                      text:
                          'Granite does not render any content. There is '
                          'no Rust crate, no Flutter plugin for it, no '
                          'FFI. The engine itself has not been written.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const _SectionHeader(
                  title: 'Stack', icon: LucideIcons.layers),
              const GlassContainer(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StackRow(label: 'Core', value: 'Rust'),
                    _StackRow(label: 'GPU shaders', value: 'WGSL'),
                    _StackRow(
                        label: 'Layout',
                        value: 'Taffy (Druid team, MIT)'),
                    _StackRow(
                        label: 'HTML',
                        value: 'html5ever (Servo, MPL-2.0)'),
                    _StackRow(
                        label: 'CSS',
                        value: 'cssparser + selectors (Servo, MPL-2.0)'),
                    _StackRow(label: 'JS (stage 3)', value: 'Boa (MIT)'),
                    _StackRow(label: 'JS (stage 4)', value: 'Deno-V8 (MIT)'),
                    _StackRow(label: 'Embedder', value: 'Dart (Flutter)'),
                    _StackRow(label: 'License', value: 'MPL-2.0'),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const _SectionHeader(
                  title: 'Resources', icon: LucideIcons.bookOpen),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    _ResourceRow(
                      icon: LucideIcons.fileText,
                      label: 'engines/granite/ENGINE.md',
                      subtitle: 'Full plan with checkboxes',
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text(
                                'Open engines/granite/ENGINE.md in your editor.'),
                          ),
                        );
                      },
                    ),
                    const _Divider(),
                    _ResourceRow(
                      icon: LucideIcons.github,
                      label: 'engines/granite/README.md',
                      subtitle: 'Status overview',
                      onTap: () {},
                    ),
                    const _Divider(),
                    _ResourceRow(
                      icon: LucideIcons.bookOpen,
                      label: 'engines/granite/docs/README.md',
                      subtitle: 'Design doc conventions',
                      onTap: () {},
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.alertTriangle,
                      size: 18,
                      color: theme.tertiary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This is a developer surface. Toggling Granite on '
                        'will fall back to Gecko for now. The option is '
                        'here so you can follow progress and verify the '
                        'wiring before stage 1 lands.',
                        style: GlassTextStyles.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a confirmation dialog before switching the engine to Granite.
///
/// The dialog is explicit about the risks and the current stage so the
/// user cannot enable Granite without reading what they're getting
/// into. Returns true if the user confirmed, false otherwise.
Future<bool> _confirmGraniteSwitch(
  BuildContext context,
  SettingsController settings,
  String requestedMode,
) async {
  // If the user is switching *away* from Granite, no confirmation is
  // needed.
  if (requestedMode != ZenithConstants.engineModeGranite) {
    await settings.setEngineMode(requestedMode);
    return true;
  }
  // If the user is already on Granite, the radio tap is a no-op but we
  // still want a clean "no change" behavior.
  if (settings.engineMode == ZenithConstants.engineModeGranite) {
    return true;
  }

  final theme = context.read<ThemeController>().currentEffectiveTheme;
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return AlertDialog(
        backgroundColor: theme.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        actionsPadding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        title: const Row(
          children: [
            Icon(
              LucideIcons.alertTriangle,
              color: GlassColors.accentPink,
              size: 24,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'WARNING: Granite Engine',
                style: TextStyle(
                  color: GlassColors.accentPink,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: GlassColors.accentPink.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: GlassColors.accentPink.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'The Granite engine is in Stage 0 (pre-design). '
                    'It does not exist yet. Enabling it provides zero '
                    'rendering benefit — all pages will continue to be '
                    'rendered by Gecko (Mozilla).',
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'WHY YOU SHOULD NOT ENABLE THIS:',
                  style: TextStyle(
                    color: GlassColors.accentPink,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                const _Risk(
                  ok: false,
                  text:
                      'No custom engine ships. You are still running '
                      'GeckoView with zero changes.',
                ),
                const _Risk(
                  ok: false,
                  text:
                      'A persistent warning banner appears on every page '
                      'until you switch back to Gecko.',
                ),
                const _Risk(
                  ok: false,
                  text:
                      'No performance, privacy, or compatibility '
                      'improvements whatsoever.',
                ),
                const _Risk(
                  ok: false,
                  text:
                      'This toggle exists only for developers tracking '
                      'the Granite project roadmap.',
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: GlassColors.accentCyan.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: GlassColors.accentCyan.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.check,
                          size: 16, color: GlassColors.accentCyan),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Gecko (Mozilla) is the default and recommended '
                          'engine. Fast, secure, privacy-focused.',
                          style: GlassTextStyles.bodySmall.copyWith(
                            color: GlassColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'For developers and project contributors only. '
                  'If you are a regular user, select CANCEL and stay on '
                  'Gecko.',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textMuted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(
              foregroundColor: GlassColors.accentCyan,
            ),
            child: const Text(
              'CANCEL — STAY ON GECKO',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: GlassColors.accentPink,
            ),
            child: const Text(
              'I UNDERSTAND THE RISKS, ENABLE',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 11,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      );
    },
  );

  if (confirmed == true) {
    await settings.setEngineMode(ZenithConstants.engineModeGranite);
    return true;
  }
  return false;
}

class _Risk extends StatelessWidget {
  final bool ok;
  final String text;
  const _Risk({required this.ok, required this.text});
  @override
  Widget build(BuildContext context) {
    final color = ok ? GlassColors.accentCyan : GlassColors.accentPink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ok ? LucideIcons.check : LucideIcons.x,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textSecondary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});
  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: theme.primary),
          const SizedBox(width: 6),
          Text(
            title.toUpperCase(),
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.primary,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EngineChoice extends StatelessWidget {
  final String value;
  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final String groupValue;
  final ValueChanged<String> onChanged;
  const _EngineChoice({
    required this.value,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.groupValue,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final selected = groupValue == value;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(value),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon,
                size: 20,
                color: selected
                    ? theme.secondary
                    : GlassColors.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(title,
                            style: GlassTextStyles.bodyMedium.copyWith(
                              color: GlassColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            )),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: selected
                              ? theme.secondary.withValues(alpha: 0.18)
                              : GlassColors.glassWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selected
                                ? theme.secondary
                                : GlassColors.glassBorder,
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          trailing,
                          style: GlassTextStyles.labelSmall.copyWith(
                            color: selected
                                ? theme.secondary
                                : GlassColors.textMuted,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: GlassTextStyles.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _RadioDot(selected: selected, color: theme.secondary),
          ],
        ),
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  final bool selected;
  final Color color;
  const _RadioDot({required this.selected, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? color : GlassColors.glassBorder,
          width: 2,
        ),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                ),
              ),
            )
          : null,
    );
  }
}

class _StageRow extends StatelessWidget {
  final int stage;
  final String title;
  final bool done;
  final String detail;
  const _StageRow({
    required this.stage,
    required this.title,
    required this.done,
    required this.detail,
  });
  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final color = done ? theme.secondary : GlassColors.textMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? theme.secondary.withValues(alpha: 0.18)
                  : GlassColors.glassWhite,
              border: Border.all(color: color, width: 0.8),
            ),
            alignment: Alignment.center,
            child: done
                ? Icon(LucideIcons.check, size: 14, color: color)
                : Text('$stage',
                    style: GlassTextStyles.labelSmall.copyWith(color: color)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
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

class _Bullet extends StatelessWidget {
  final bool ok;
  final String text;
  const _Bullet({required this.ok, required this.text});
  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final color = ok ? theme.secondary : GlassColors.textMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok ? LucideIcons.check : LucideIcons.x, size: 14, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: GlassTextStyles.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _StackRow extends StatelessWidget {
  final String label;
  final String value;
  const _StackRow({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResourceRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  const _ResourceRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 16, color: GlassColors.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: GlassTextStyles.bodyMedium
                          .copyWith(color: GlassColors.textPrimary)),
                  Text(subtitle, style: GlassTextStyles.bodySmall),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight,
                size: 14, color: GlassColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 10),
      child: Divider(
        color: GlassColors.glassBorder,
        height: 1,
        thickness: 0.5,
      ),
    );
  }
}
