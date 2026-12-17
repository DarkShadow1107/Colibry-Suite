import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/clock_provider.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/glass_container.dart';
import '../../ui/widgets/analog_clock_widget.dart';
import '../../ui/widgets/digital_clock_display.dart';
import 'settings_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final clock = context.watch<ClockProvider>();
    final theme = context.watch<ThemeSettings>().currentTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
            child: Column(
              children: [
                Row(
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
                              blurRadius: 10),
                        ],
                      ),
                      child: const Center(
                        child: Text('Z',
                            style: TextStyle(
                                fontSize: 18,
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('COLIBRY CLOCK',
                              style: GlassTextStyles.labelSmall.copyWith(
                                color: theme.secondary,
                                letterSpacing: 2.0,
                                fontSize: 9,
                              )),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const SettingsSheet(),
                        );
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: GlassColors.glassWhite,
                          shape: BoxShape.circle,
                          border: Border.all(color: GlassColors.glassBorder),
                        ),
                        child: Icon(Icons.settings_rounded,
                            size: 18, color: theme.secondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  width: 260,
                  height: 260,
                  alignment: Alignment.center,
                  child: AnalogClockWidget(time: clock.now, size: 260),
                ),
                const SizedBox(height: 24),
                GlassContainer(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    children: [
                      const DigitalClockDisplay(),
                      const SizedBox(height: 16),
                      Text(
                        DateFormat('EEEE, MMMM d, yyyy').format(clock.now),
                        style: GlassTextStyles.bodyMedium
                            .copyWith(color: GlassColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GlassContainer(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _InfoItem(
                        icon: Icons.language_rounded,
                        label: 'TIME ZONE',
                        value: clock.timezoneOffset,
                        color: theme.primary,
                      ),
                      _InfoItem(
                        icon: Icons.wb_sunny_rounded,
                        label: 'DAY OF YEAR',
                        value: DateFormat('D').format(clock.now),
                        color: theme.secondary,
                      ),
                      _InfoItem(
                        icon: Icons.schedule_rounded,
                        label: 'WEEK',
                        value: 'W${DateFormat('w').format(clock.now)}',
                        color: theme.tertiary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        const TextSpan(
                            text: '────  ',
                            style: TextStyle(
                                color: GlassColors.glassBorder, fontSize: 10)),
                        TextSpan(
                          text: 'Clock  ·  v1.0',
                          style: GlassTextStyles.labelSmall,
                        ),
                        const TextSpan(
                            text: '  ────',
                            style: TextStyle(
                                color: GlassColors.glassBorder, fontSize: 10)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(height: 8),
        Text(label, style: GlassTextStyles.labelSmall.copyWith(fontSize: 8)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}
