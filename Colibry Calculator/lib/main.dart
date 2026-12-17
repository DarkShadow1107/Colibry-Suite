import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'providers/calculator_provider.dart';
import 'providers/theme_settings.dart';
import 'services/settings_service.dart';
import 'ui/theme/colors.dart';
import 'ui/theme/text_styles.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/animated_gradient_bg.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/scientific_screen.dart';
import 'ui/screens/converter_screen.dart';
import 'ui/screens/extra_calculator_screens.dart';
import 'ui/screens/extra_calculator_screens_2.dart';
import 'ui/screens/extra_calculator_screens_3.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final settingsService = SettingsService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CalculatorProvider()),
        ChangeNotifierProvider(create: (_) => ThemeSettings(settingsService)),
      ],
      child: const ZenithCalcApp(),
    ),
  );
}

class ZenithCalcApp extends StatefulWidget {
  const ZenithCalcApp({super.key});

  @override
  State<ZenithCalcApp> createState() => _ZenithCalcAppState();
}

class _ZenithCalcAppState extends State<ZenithCalcApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await context.read<ThemeSettings>().load();
        if (!mounted) return;
        final settingsService = SettingsService();
        final mem = await settingsService.getMemory();
        final history = await settingsService.getHistory();
        final modeIndex = await settingsService.getMode();
        if (!mounted) return;
        final calc = context.read<CalculatorProvider>();
        calc.loadMemory(mem);
        calc.loadHistory(history);
        if (modeIndex >= 0 && modeIndex < CalculatorMode.values.length) {
          calc.loadMode(CalculatorMode.values[modeIndex]);
        }
      } catch (e) {
        // Startup settings are optional; a storage/platform failure must not
        // prevent the calculator from opening with safe defaults.
        debugPrint('Calculator settings could not be restored: $e');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    // Rebuild the app shell only for navigation changes, not for each digit,
    // conversion update or history change.
    context.select<CalculatorProvider, CalculatorMode>((value) => value.mode);
    final calcProvider = context.read<CalculatorProvider>();

    return MaterialApp(
      title: 'Calculator',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: AnimatedGradientBg(
        theme: themeSettings.currentTheme,
        child: _MainShell(provider: calcProvider),
      ),
    );
  }
}

class _MainShell extends StatelessWidget {
  final CalculatorProvider provider;

  const _MainShell({required this.provider});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1000) {
          return _buildDesktopWithSidebar(context, theme);
        } else {
          return _buildMobileWithNavbar(context, theme);
        }
      },
    );
  }

  Widget _buildDesktopWithSidebar(
    BuildContext context,
    ZenithThemeColors theme,
  ) {
    return Row(
      children: [
        _buildSidebar(context, theme),
        Expanded(child: _buildCurrentScreen()),
      ],
    );
  }

  Widget _buildMobileWithNavbar(BuildContext context, ZenithThemeColors theme) {
    return Column(
      children: [
        Expanded(child: _buildCurrentScreen()),
        _buildMobileFeatureBar(context, theme),
      ],
    );
  }

  Widget _buildSidebar(BuildContext context, ZenithThemeColors theme) {
    final items = _navItems();

    return Container(
      width: 236,
      decoration: const BoxDecoration(
        color: GlassColors.glassWhite,
        border: Border(right: BorderSide(color: GlassColors.glassBorder)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 16, 10),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: theme.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: theme.primary.withValues(alpha: 0.36),
                      ),
                    ),
                    child: Icon(
                      LucideIcons.calculator,
                      size: 19,
                      color: theme.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'FEATURES',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 16, 12),
              child: Text(
                'Choose a calculator mode',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
            ),
            const Divider(height: 1, color: GlassColors.glassBorder),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  return _buildDesktopFeatureTile(items[index], theme);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopFeatureTile(_NavItem entry, ZenithThemeColors theme) {
    final selected = provider.mode == entry.mode;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => provider.setMode(entry.mode),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: selected
                ? theme.primary.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: selected
                ? Border.all(color: theme.primary.withValues(alpha: 0.42))
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected
                      ? theme.primary.withValues(alpha: 0.2)
                      : GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  entry.icon,
                  size: 19,
                  color: selected ? theme.secondary : GlassColors.textMuted,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: selected
                            ? GlassColors.textPrimary
                            : GlassColors.textSecondary,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: selected
                            ? theme.secondary.withValues(alpha: 0.78)
                            : GlassColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(LucideIcons.check, size: 16, color: theme.secondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileFeatureBar(BuildContext context, ZenithThemeColors theme) {
    final selected = _navItems().firstWhere(
      (entry) => entry.mode == provider.mode,
    );

    return Container(
      decoration: BoxDecoration(
        color: GlassColors.backgroundCard.withValues(alpha: 0.95),
        border: const Border(top: BorderSide(color: GlassColors.glassBorder)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              Tooltip(
                message: 'All calculator features',
                child: Material(
                  color: theme.primary.withValues(alpha: 0.17),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                    side: BorderSide(
                      color: theme.primary.withValues(alpha: 0.34),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _showFeatureMenu(context, theme),
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(LucideIcons.menu, size: 20),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'CURRENT FEATURE',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: GlassColors.textMuted,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selected.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: GlassColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: theme.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(selected.icon, size: 18, color: theme.secondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFeatureMenu(BuildContext context, ZenithThemeColors theme) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.56),
      builder: (sheetContext) {
        return _FeatureMenuSheet(
          items: _navItems(),
          selectedMode: provider.mode,
          theme: theme,
          onSelected: (mode) {
            provider.setMode(mode);
            Navigator.of(sheetContext).pop();
          },
        );
      },
    );
  }

  Widget _buildCurrentScreen() {
    switch (provider.mode) {
      case CalculatorMode.standard:
        return const HomeScreen();
      case CalculatorMode.scientific:
        return const ScientificScreen();
      case CalculatorMode.converter:
        return const ConverterScreen();
      case CalculatorMode.programmer:
        return const ProgrammerScreen();
      case CalculatorMode.equation:
        return const EquationScreen();
      case CalculatorMode.graph:
        return const GraphScreen();
      case CalculatorMode.statistics:
        return const StatisticsScreen();
      case CalculatorMode.matrix:
        return const MatrixScreen();
      case CalculatorMode.complex:
        return const ComplexScreen();
      case CalculatorMode.base:
        return const ProgrammerScreen();
      case CalculatorMode.dateCalc:
        return const DateCalcScreen();
      case CalculatorMode.loan:
        return const LoanScreen();
      case CalculatorMode.tip:
        return const TipScreen();
      case CalculatorMode.bmi:
        return const BmiScreen();
      case CalculatorMode.age:
        return const AgeScreen();
    }
  }
}

class _NavItem {
  final CalculatorMode mode;
  final IconData icon;
  final String label;
  final String shortLabel;
  final String description;

  const _NavItem(
    this.mode,
    this.icon,
    this.label,
    this.shortLabel,
    this.description,
  );
}

List<_NavItem> _navItems() => const [
  _NavItem(
    CalculatorMode.standard,
    LucideIcons.calculator,
    'Standard',
    'STD',
    'Everyday arithmetic',
  ),
  _NavItem(
    CalculatorMode.scientific,
    LucideIcons.flaskConical,
    'Scientific',
    'SCI',
    'Advanced functions and constants',
  ),
  _NavItem(
    CalculatorMode.converter,
    LucideIcons.arrowRightLeft,
    'Converter',
    'CNV',
    'Units, currency, and angles',
  ),
  _NavItem(
    CalculatorMode.programmer,
    LucideIcons.binary,
    'Programmer',
    'PRG',
    'Bases, bits, and logic',
  ),
  _NavItem(
    CalculatorMode.equation,
    LucideIcons.functionSquare,
    'Equation',
    'EQN',
    'Linear and polynomial solving',
  ),
  _NavItem(
    CalculatorMode.graph,
    LucideIcons.lineChart,
    'Graph',
    'GRF',
    'Function plots in a safe viewport',
  ),
  _NavItem(
    CalculatorMode.statistics,
    LucideIcons.barChart2,
    'Statistics',
    'STA',
    'Data summaries and distributions',
  ),
  _NavItem(
    CalculatorMode.matrix,
    LucideIcons.layoutGrid,
    'Matrix',
    'MTX',
    'Matrix operations and inverse',
  ),
  _NavItem(
    CalculatorMode.complex,
    LucideIcons.compass,
    'Complex',
    'CPX',
    'Complex number arithmetic',
  ),
  _NavItem(
    CalculatorMode.base,
    LucideIcons.binary,
    'Base',
    'BSC',
    'Quick base conversion',
  ),
  _NavItem(
    CalculatorMode.dateCalc,
    LucideIcons.calendar,
    'Date',
    'DAT',
    'Date differences and offsets',
  ),
  _NavItem(
    CalculatorMode.loan,
    LucideIcons.banknote,
    'Loan',
    'LON',
    'Repayment and interest estimates',
  ),
  _NavItem(
    CalculatorMode.tip,
    LucideIcons.receipt,
    'Tip',
    'TIP',
    'Split bills and calculate tips',
  ),
  _NavItem(
    CalculatorMode.bmi,
    LucideIcons.heartPulse,
    'BMI',
    'BMI',
    'Body mass index',
  ),
  _NavItem(
    CalculatorMode.age,
    LucideIcons.cake,
    'Age',
    'AGE',
    'Exact age and date milestones',
  ),
];

class _FeatureMenuSheet extends StatelessWidget {
  final List<_NavItem> items;
  final CalculatorMode selectedMode;
  final ZenithThemeColors theme;
  final ValueChanged<CalculatorMode> onSelected;

  const _FeatureMenuSheet({
    required this.items,
    required this.selectedMode,
    required this.theme,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.48,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: GlassColors.backgroundCard.withValues(alpha: 0.98),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: const Border(
              top: BorderSide(color: GlassColors.glassBorder),
              left: BorderSide(color: GlassColors.glassBorder),
              right: BorderSide(color: GlassColors.glassBorder),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GlassColors.textMuted,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Calculator features',
                              style: GlassTextStyles.titleSmall.copyWith(
                                color: GlassColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Scroll and choose a workspace',
                              style: GlassTextStyles.bodySmall.copyWith(
                                color: GlassColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close features',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(LucideIcons.x, size: 20),
                        color: GlassColors.textSecondary,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 22),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      return _buildFeatureTile(items[index]);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFeatureTile(_NavItem entry) {
    final selected = entry.mode == selectedMode;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onSelected(entry.mode),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: selected
                ? theme.primary.withValues(alpha: 0.16)
                : GlassColors.glassWhite.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? theme.primary.withValues(alpha: 0.44)
                  : GlassColors.glassBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected
                      ? theme.primary.withValues(alpha: 0.2)
                      : GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  entry.icon,
                  size: 20,
                  color: selected ? theme.secondary : GlassColors.textSecondary,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.label,
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: GlassColors.textPrimary,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      entry.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: selected
                            ? theme.secondary.withValues(alpha: 0.82)
                            : GlassColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? LucideIcons.checkCircle2 : LucideIcons.chevronRight,
                size: 18,
                color: selected ? theme.secondary : GlassColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
