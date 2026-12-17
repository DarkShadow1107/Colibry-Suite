import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/calculator_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/calculator_button.dart';
import '../widgets/number_display.dart';
import '../widgets/history_panel.dart';
import 'settings_sheet.dart';

class ScientificScreen extends StatelessWidget {
  const ScientificScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CalculatorProvider>();
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildHeader(context, theme),
                      _buildSettingsButton(context, theme),
                    ],
                  ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
                  const SizedBox(height: 16),
                  GlassContainer(
                        padding: const EdgeInsets.all(16),
                        borderRadius: 24,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            NumberDisplay(
                              expression: provider.expression,
                              result: provider.result,
                              hasMemory: provider.hasMemory,
                            ),
                            const SizedBox(height: 12),
                            _buildMemoryRow(context, provider, theme),
                            const SizedBox(height: 10),
                            _buildScientificFunctions(provider, theme),
                            const SizedBox(height: 6),
                            _buildButtonGrid(provider, theme),
                          ],
                        ),
                      )
                      .animate()
                      .fadeIn(duration: 600.ms, delay: 100.ms)
                      .slideY(begin: 0.05),
                  const SizedBox(height: 10),
                  const _AppVersionFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMemoryRow(
    BuildContext context,
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    return Row(
      children: [
        _memoryBtn(
          'MC',
          provider.hasMemory ? () => provider.memoryClear() : null,
          theme,
        ),
        const SizedBox(width: 6),
        _memoryBtn(
          'MR',
          provider.hasMemory ? () => provider.memoryRecall() : null,
          theme,
        ),
        const SizedBox(width: 6),
        _memoryBtn('M+', () => provider.memoryAdd(), theme),
        const SizedBox(width: 6),
        _memoryBtn('M-', () => provider.memorySubtract(), theme),
        const Spacer(),
        IconButton(
          onPressed: () => HistoryPanel.show(context, provider, theme),
          icon: Icon(LucideIcons.history, size: 18, color: theme.secondary),
          splashRadius: 18,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  Widget _memoryBtn(
    String label,
    VoidCallback? onTap,
    ZenithThemeColors theme,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: onTap != null
                ? theme.secondary.withValues(alpha: 0.3)
                : GlassColors.glassBorder,
          ),
        ),
        child: Text(
          label,
          style: GlassTextStyles.bodySmall.copyWith(
            color: onTap != null ? theme.secondary : GlassColors.textMuted,
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
        ),
      ),
    );
  }

  Widget _buildScientificFunctions(
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    return Column(
      children: [
        Row(
          children: [
            _sciBtn('sin', () => provider.inputFunction('sin'), theme),
            const SizedBox(width: 6),
            _sciBtn('cos', () => provider.inputFunction('cos'), theme),
            const SizedBox(width: 6),
            _sciBtn('tan', () => provider.inputFunction('tan'), theme),
            const SizedBox(width: 6),
            _sciBtn('log', () => provider.inputFunction('log'), theme),
            const SizedBox(width: 6),
            _sciBtn('ln', () => provider.inputFunction('ln'), theme),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _sciBtn('asin', () => provider.inputFunction('asin'), theme),
            const SizedBox(width: 6),
            _sciBtn('acos', () => provider.inputFunction('acos'), theme),
            const SizedBox(width: 6),
            _sciBtn('atan', () => provider.inputFunction('atan'), theme),
            const SizedBox(width: 6),
            _sciBtn('\u221A', () => provider.inputFunction('sqrt'), theme),
            const SizedBox(width: 6),
            _sciBtn('x\u00B2', () {
              provider.inputOperator('^');
              provider.inputNumber('2');
            }, theme),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _sciBtn(
              '\u03C0',
              () => provider.inputConstant('\u03C0'),
              theme,
              accentColor: theme.primary,
            ),
            const SizedBox(width: 6),
            _sciBtn(
              'e',
              () => provider.inputConstant('e'),
              theme,
              accentColor: theme.primary,
            ),
            const SizedBox(width: 6),
            _sciBtn(
              '(',
              () => provider.inputParenthesis('('),
              theme,
              accentColor: theme.primary,
            ),
            const SizedBox(width: 6),
            _sciBtn(
              ')',
              () => provider.inputParenthesis(')'),
              theme,
              accentColor: theme.primary,
            ),
            const SizedBox(width: 6),
            _sciBtn(
              'n!',
              () => provider.inputFactorial(),
              theme,
              accentColor: theme.primary,
            ),
          ],
        ),
      ],
    );
  }

  Widget _sciBtn(
    String label,
    VoidCallback onTap,
    ZenithThemeColors theme, {
    Color? accentColor,
  }) {
    return Expanded(
      child: SizedBox(
        height: 38,
        child: CalculatorButton(
          label: label,
          onTap: onTap,
          accent: true,
          accentColor: accentColor ?? theme.secondary,
          small: true,
          outlined: accentColor != null,
        ),
      ),
    );
  }

  Widget _buildButtonGrid(
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _btn(
                'C',
                () => provider.clear(),
                accent: true,
                accentColor: GlassColors.accentPink,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _btn(
                '\u232B',
                () => provider.backspace(),
                accent: true,
                accentColor: GlassColors.accentPink,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _btn(
                '%',
                () => provider.percentage(),
                accentColor: theme.secondary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _btn(
                '\u00F7',
                () => provider.inputOperator('\u00F7'),
                accentColor: theme.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _btn('7', () => provider.inputNumber('7'))),
            const SizedBox(width: 8),
            Expanded(child: _btn('8', () => provider.inputNumber('8'))),
            const SizedBox(width: 8),
            Expanded(child: _btn('9', () => provider.inputNumber('9'))),
            const SizedBox(width: 8),
            Expanded(
              child: _btn(
                '\u00D7',
                () => provider.inputOperator('\u00D7'),
                accentColor: theme.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _btn('4', () => provider.inputNumber('4'))),
            const SizedBox(width: 8),
            Expanded(child: _btn('5', () => provider.inputNumber('5'))),
            const SizedBox(width: 8),
            Expanded(child: _btn('6', () => provider.inputNumber('6'))),
            const SizedBox(width: 8),
            Expanded(
              child: _btn(
                '-',
                () => provider.inputOperator('-'),
                accentColor: theme.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _btn('1', () => provider.inputNumber('1'))),
            const SizedBox(width: 8),
            Expanded(child: _btn('2', () => provider.inputNumber('2'))),
            const SizedBox(width: 8),
            Expanded(child: _btn('3', () => provider.inputNumber('3'))),
            const SizedBox(width: 8),
            Expanded(
              child: _btn(
                '+',
                () => provider.inputOperator('+'),
                accentColor: theme.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _btn('0', () => provider.inputNumber('0')),
            ),
            const SizedBox(width: 8),
            Expanded(child: _btn('.', () => provider.inputDecimal())),
            const SizedBox(width: 8),
            Expanded(
              child: _btn(
                '=',
                () => provider.evaluate(),
                equals: true,
                accentColor: theme.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _btn(
    String label,
    VoidCallback onTap, {
    bool accent = false,
    bool equals = false,
    Color? accentColor,
  }) {
    return SizedBox(
      height: 48,
      child: CalculatorButton(
        label: label,
        onTap: onTap,
        accent: accent,
        equals: equals,
        accentColor: accentColor,
        small: true,
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ZenithThemeColors theme) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.primary,
            gradient: theme.gradientPrimaryToSecondary(),
            boxShadow: [
              BoxShadow(
                color: theme.secondary.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Icon(
            LucideIcons.flaskConical,
            color: GlassColors.textPrimary,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SCIENTIFIC',
              style: GlassTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                fontSize: 18,
              ),
            ),
            Text(
              'ADVANCED FUNCTIONS',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSettingsButton(BuildContext context, ZenithThemeColors theme) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        shape: BoxShape.circle,
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: IconButton(
        icon: const Icon(
          LucideIcons.settings,
          size: 18,
          color: GlassColors.textSecondary,
        ),
        onPressed: () => SettingsSheet.show(context),
        splashRadius: 18,
      ),
    );
  }
}

class _AppVersionFooter extends StatelessWidget {
  const _AppVersionFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(width: 14, height: 1, color: GlassColors.glassBorder),
          const SizedBox(width: 10),
          Text(
            'Calculator  \u00B7  v1.0',
            style: GlassTextStyles.labelSmall.copyWith(
              color: GlassColors.textMuted,
              fontSize: 10,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(width: 10),
          Container(width: 14, height: 1, color: GlassColors.glassBorder),
        ],
      ),
    );
  }
}
