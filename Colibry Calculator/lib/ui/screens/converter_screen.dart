import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/calculator_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/unit_conversion.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import 'settings_sheet.dart';

class ConverterScreen extends StatefulWidget {
  const ConverterScreen({super.key});

  @override
  State<ConverterScreen> createState() => _ConverterScreenState();
}

class _ConverterScreenState extends State<ConverterScreen> {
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
                      _buildHeader(theme),
                      _buildSettingsButton(theme),
                    ],
                  ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
                  const SizedBox(height: 16),
                  GlassContainer(
                        padding: const EdgeInsets.all(20),
                        borderRadius: 24,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildCategorySelector(provider, theme),
                            const SizedBox(height: 20),
                            _buildFromInput(provider, theme),
                            const SizedBox(height: 12),
                            _buildSwapButton(provider, theme),
                            const SizedBox(height: 12),
                            _buildToOutput(provider, theme),
                            if (provider.converterCategory ==
                                UnitCategory.currency)
                              _buildCurrencyStatus(provider, theme),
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

  Widget _buildCurrencyStatus(
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    final checkedAt = provider.currencyCheckedAt;
    final localizations = MaterialLocalizations.of(context);
    final message = provider.currencyLoading
        ? 'Checking rates…'
        : checkedAt == null
        ? 'Offline estimates'
        : 'Rates checked ${localizations.formatShortDate(checkedAt)}'
              '${provider.currencyRefreshFailed ? ' · cached' : ''}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
              ),
            ),
          ),
          TextButton(
            onPressed: provider.currencyLoading
                ? null
                : provider.refreshCurrencyRates,
            child: const Text('Refresh rates'),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySelector(
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CATEGORY',
          style: GlassTextStyles.labelSmall.copyWith(color: theme.primary),
        ),
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _showCategorySheet(provider, theme),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: theme.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.primary.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.arrowRightLeft,
                  size: 16,
                  color: theme.secondary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    UnitConversionData.categoryNames[provider
                            .converterCategory] ??
                        'LENGTH',
                    overflow: TextOverflow.ellipsis,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: theme.secondary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(LucideIcons.chevronDown, size: 14, color: theme.secondary),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showCategorySheet(
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    final categories = UnitCategory.values.toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.55,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.arrowRightLeft,
                    size: 18,
                    color: theme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'CATEGORIES',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                itemCount: categories.length,
                itemBuilder: (_, i) {
                  final category = categories[i];
                  final name =
                      UnitConversionData.categoryNames[category] ?? 'UNKNOWN';
                  final selected = provider.converterCategory == category;

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      provider.setConverterCategory(category);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.primary.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? theme.primary
                              : GlassColors.glassBorder,
                          width: selected ? 1.2 : 0.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: selected
                                    ? theme.secondary
                                    : GlassColors.textPrimary,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (selected)
                            Icon(
                              LucideIcons.check,
                              size: 18,
                              color: theme.secondary,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildFromInput(CalculatorProvider provider, ZenithThemeColors theme) {
    final units = UnitConversionData.units[provider.converterCategory]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildUnitSelector(
          provider,
          theme,
          provider.converterFromUnit,
          units,
          (unit) => provider.setConverterFromUnit(unit),
          'FROM',
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => _showNumberInput(provider, theme),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GlassColors.glassBorder),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.centerRight,
            child: Text(
              _formatConverterInput(provider.converterInput),
              style: GlassTextStyles.titleMedium.copyWith(
                color: GlassColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showNumberInput(CalculatorProvider provider, ZenithThemeColors theme) {
    final controller = TextEditingController(
      text: _formatConverterInput(provider.converterInput),
    );

    final sheet = showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(LucideIcons.pencil, size: 18, color: theme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'ENTER VALUE',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                textInputAction: TextInputAction.done,
                style: GlassTextStyles.titleLarge.copyWith(
                  color: GlassColors.textPrimary,
                  fontSize: 28,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: GlassColors.glassWhite,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: GlassColors.glassBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: GlassColors.glassBorder,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: GlassColors.accentCyan),
                  ),
                ),
                onSubmitted: (value) {
                  final parsed = double.tryParse(value);
                  if (parsed != null) {
                    provider.setConverterInput(parsed);
                  }
                  Navigator.pop(ctx);
                },
              ),
            ),
            const SizedBox(height: 12),
            _buildNumPad(provider, theme, controller, ctx),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    sheet.whenComplete(controller.dispose);
  }

  Widget _buildNumPad(
    CalculatorProvider provider,
    ZenithThemeColors theme,
    TextEditingController controller,
    BuildContext sheetContext,
  ) {
    void updateDisplay() {
      final parsed = double.tryParse(controller.text);
      if (parsed != null) {
        provider.setConverterInput(parsed);
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Row(
            children: [
              _numPadBtn('7', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadBtn('8', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadBtn('9', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadActionBtn('\u232B', () {
                if (controller.text.isNotEmpty) {
                  controller.text = controller.text.substring(
                    0,
                    controller.text.length - 1,
                  );
                  updateDisplay();
                }
              }, theme),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _numPadBtn('4', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadBtn('5', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadBtn('6', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadActionBtn('C', () {
                controller.text = '0';
                updateDisplay();
              }, theme),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _numPadBtn('1', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadBtn('2', controller, updateDisplay),
              const SizedBox(width: 6),
              _numPadBtn('3', controller, updateDisplay),
              const SizedBox(width: 6),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: () {
                      final parsed = double.tryParse(controller.text);
                      if (parsed != null) {
                        provider.setConverterInput(parsed);
                      }
                      Navigator.pop(sheetContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'OK',
                      style: GlassTextStyles.labelLarge.copyWith(
                        color: GlassColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: _numPadBtn('0', controller, updateDisplay)),
              const SizedBox(width: 6),
              _numPadBtn('.', controller, updateDisplay),
            ],
          ),
        ],
      ),
    );
  }

  Widget _numPadBtn(
    String label,
    TextEditingController controller,
    VoidCallback update,
  ) {
    return Expanded(
      child: SizedBox(
        height: 40,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              if (controller.text == '0' && label != '.') {
                controller.text = label;
              } else {
                controller.text += label;
              }
              update();
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: GlassTextStyles.bodyLarge.copyWith(
                  color: GlassColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _numPadActionBtn(
    String label,
    VoidCallback onTap,
    ZenithThemeColors theme,
  ) {
    return Expanded(
      child: SizedBox(
        height: 40,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                color: GlassColors.glassWhiteSelected,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: GlassTextStyles.bodyLarge.copyWith(
                  color: theme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSwapButton(
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    return Center(
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          shape: BoxShape.circle,
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: IconButton(
          icon: Icon(LucideIcons.arrowUpDown, size: 18, color: theme.secondary),
          onPressed: () => provider.swapConverterUnits(),
          splashRadius: 18,
        ),
      ),
    );
  }

  Widget _buildToOutput(CalculatorProvider provider, ZenithThemeColors theme) {
    final units = UnitConversionData.units[provider.converterCategory]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildUnitSelector(
          provider,
          theme,
          provider.converterToUnit,
          units,
          (unit) => provider.setConverterToUnit(unit),
          'TO',
        ),
        const SizedBox(height: 8),
        Container(
          height: 56,
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: GlassColors.glassBorder),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.centerRight,
          child: Text(
            _formatResult(provider.converterResult),
            style: GlassTextStyles.titleMedium.copyWith(
              color: theme.secondary,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnitSelector(
    CalculatorProvider provider,
    ZenithThemeColors theme,
    String currentUnit,
    List<UnitInfo> units,
    void Function(String) onSelect,
    String label,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GlassTextStyles.labelSmall.copyWith(
            color: GlassColors.textSecondary,
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () =>
              _showUnitPicker(theme, units, currentUnit, onSelect, label),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: theme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.primary.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentUnit,
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: theme.secondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(LucideIcons.chevronDown, size: 12, color: theme.secondary),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showUnitPicker(
    ZenithThemeColors theme,
    List<UnitInfo> units,
    String currentUnit,
    void Function(String) onSelect,
    String label,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.5,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(LucideIcons.ruler, size: 18, color: theme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'SELECT $label UNIT',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                itemCount: units.length,
                itemBuilder: (_, i) {
                  final unit = units[i];
                  final selected = currentUnit == unit.symbol;

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      onSelect(unit.symbol);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.primary.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? theme.primary
                              : GlassColors.glassBorder,
                          width: selected ? 1.2 : 0.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              unit.name,
                              overflow: TextOverflow.ellipsis,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: selected
                                    ? theme.secondary
                                    : GlassColors.textPrimary,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '(${unit.symbol})',
                            style: GlassTextStyles.bodySmall.copyWith(
                              color: selected
                                  ? theme.secondary
                                  : GlassColors.textMuted,
                            ),
                          ),
                          if (selected) ...[
                            const Spacer(),
                            Icon(
                              LucideIcons.check,
                              size: 18,
                              color: theme.secondary,
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  String _formatConverterInput(double value) {
    if (value == value.roundToDouble() && value.abs() < 1e15) {
      return value.toInt().toString();
    }
    final str = value.toStringAsFixed(10);
    final cleaned = str.replaceAll(RegExp(r'0+$'), '');
    if (cleaned.endsWith('.')) return cleaned.substring(0, cleaned.length - 1);
    return cleaned;
  }

  String _formatResult(double value) {
    if (value == 0) return '0';
    if (value.abs() < 0.000001 || value.abs() > 999999999) {
      return value.toStringAsExponential(6);
    }
    if (value == value.roundToDouble() && value.abs() < 1e15) {
      return value.toInt().toString();
    }
    final str = value.toStringAsFixed(12);
    final cleaned = str.replaceAll(RegExp(r'0+$'), '');
    if (cleaned.endsWith('.')) return cleaned.substring(0, cleaned.length - 1);
    return cleaned;
  }

  Widget _buildHeader(ZenithThemeColors theme) {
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
            LucideIcons.arrowRightLeft,
            color: GlassColors.textPrimary,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CONVERTER',
              style: GlassTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                fontSize: 18,
              ),
            ),
            Text(
              'UNIT CONVERSION',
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

  Widget _buildSettingsButton(ZenithThemeColors theme) {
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
