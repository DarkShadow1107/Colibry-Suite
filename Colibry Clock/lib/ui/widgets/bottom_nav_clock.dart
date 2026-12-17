import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/app_theme.dart';
import '../theme/colors.dart';

class BottomNavClock extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BottomNavClock({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: theme.backgroundCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GlassColors.glassBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: GlassColors.glassShadow,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _NavItem(
            icon: Icons.access_time_rounded,
            label: 'Clock',
            isActive: currentIndex == 0,
            theme: theme,
            onTap: () => onTap(0),
          ),
          _NavItem(
            icon: Icons.alarm_rounded,
            label: 'Alarms',
            isActive: currentIndex == 1,
            theme: theme,
            onTap: () => onTap(1),
          ),
          _NavItem(
            icon: Icons.timer_rounded,
            label: 'Stopwatch',
            isActive: currentIndex == 2,
            theme: theme,
            onTap: () => onTap(2),
          ),
          _NavItem(
            icon: Icons.hourglass_bottom_rounded,
            label: 'Timer',
            isActive: currentIndex == 3,
            theme: theme,
            onTap: () => onTap(3),
          ),
          _NavItem(
            icon: Icons.public_rounded,
            label: 'World',
            isActive: currentIndex == 4,
            theme: theme,
            onTap: () => onTap(4),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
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
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: widget.isActive ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _NavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
        child: Semantics(
            button: true,
            selected: widget.isActive,
            label: widget.label,
            child: GestureDetector(
              onTap: widget.onTap,
              behavior: HitTestBehavior.opaque,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final lerp = _controller.value;
                  return Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                    decoration: BoxDecoration(
                      color: Color.lerp(Colors.transparent,
                          widget.theme.primary.withValues(alpha: 0.15), lerp),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.icon,
                          size: 20,
                          color: Color.lerp(GlassColors.textMuted,
                              widget.theme.secondary, lerp),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: Color.lerp(GlassColors.textMuted,
                                widget.theme.secondary, lerp),
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            )));
  }
}
