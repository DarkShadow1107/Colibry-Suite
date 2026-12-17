import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../models/calendar_view_mode.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class BottomNavCalendar extends StatelessWidget {
  final CalendarViewMode currentMode;
  final ValueChanged<CalendarViewMode> onModeChanged;

  const BottomNavCalendar({
    super.key,
    required this.currentMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: theme.backgroundCard.withAlpha(235),
            border: Border(
              top: BorderSide(color: theme.border, width: 1),
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: CalendarViewMode.values.map((mode) {
                final isActive = currentMode == mode;
                return _NavItem(
                  icon: _iconForMode(mode),
                  label: mode.displayName,
                  isActive: isActive,
                  theme: theme,
                  onTap: () => onModeChanged(mode),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconForMode(CalendarViewMode mode) {
    switch (mode) {
      case CalendarViewMode.month:
        return Icons.calendar_month_outlined;
      case CalendarViewMode.week:
        return Icons.view_week_outlined;
      case CalendarViewMode.day:
        return Icons.today_outlined;
      case CalendarViewMode.agenda:
        return Icons.view_agenda_outlined;
      case CalendarViewMode.tasks:
        return Icons.checklist_outlined;
    }
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final ZenithThemeColors theme;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: 200.ms,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? theme.glassSelected : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: isActive
              ? Border.all(color: theme.borderFocused, width: 0.8)
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: isActive ? theme.secondary : theme.textMuted,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: ZenithTextStyles.bodySmall.copyWith(
                color: isActive ? theme.secondary : theme.textMuted,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
