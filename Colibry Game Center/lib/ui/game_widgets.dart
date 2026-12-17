import 'package:flutter/material.dart';
import 'package:zenith_ui/zenith_ui.dart';

mixin GameLifecycleState<T extends StatefulWidget> on State<T> {
  bool _appPaused = false;
  bool _appResumed = true;
  bool _routeVisible = true;
  late final _GameLifecycleObserver _lifecycleObserver;

  bool get gameAppPaused => _appPaused;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _appResumed = state == null || state == AppLifecycleState.resumed;
    _lifecycleObserver = _GameLifecycleObserver(_handleLifecycleState);
    WidgetsBinding.instance.addObserver(_lifecycleObserver);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = ModalRoute.isCurrentOf(context) ?? true;
    _updateGameVisibility();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_lifecycleObserver);
    super.dispose();
  }

  void _handleLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _updateGameVisibility();
  }

  void _updateGameVisibility() {
    final paused = !_appResumed || !_routeVisible;
    if (paused == _appPaused) return;
    _appPaused = paused;
    if (paused) {
      onGamePaused();
    } else {
      onGameResumed();
    }
  }

  void onGamePaused() {}

  void onGameResumed() {}
}

class _GameLifecycleObserver extends WidgetsBindingObserver {
  final ValueChanged<AppLifecycleState> onStateChanged;

  _GameLifecycleObserver(this.onStateChanged);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    onStateChanged(state);
  }
}

class GameHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback? onReset;

  const GameHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Row(
        children: [
          _CircleButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GlassTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle.toUpperCase(),
                  style: GlassTextStyles.labelSmall.copyWith(color: accent),
                ),
              ],
            ),
          ),
          if (onReset != null)
            _CircleButton(icon: Icons.refresh_rounded, onTap: onReset!),
        ],
      ),
    );
  }
}

class GamePage extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accent;
  final Widget child;
  final VoidCallback? onReset;

  const GamePage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.child,
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedGradientBg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  GameHeader(
                    title: title,
                    subtitle: subtitle,
                    accent: accent,
                    onReset: onReset,
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GamePanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;

  const GamePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: radius,
      padding: padding,
      color: color,
      child: child,
    );
  }
}

class GameStatRow extends StatelessWidget {
  final List<Widget> children;

  const GameStatRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(child: children[index]),
        ],
      ],
    );
  }
}

class GameStat extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const GameStat({
    super.key,
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label $value',
      child: GamePanel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        radius: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: GlassTextStyles.titleSmall.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GameAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color accent;
  final bool filled;

  const GameAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.accent,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    final semanticLabel = label.isEmpty ? 'Play random game' : label;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      child: SizedBox(
        height: 46,
        child:
            filled
                ? ElevatedButton.icon(
                  onPressed: onPressed,
                  icon: Icon(icon, size: 18),
                  label: Text(
                    label.toUpperCase(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: accent.withValues(alpha: 0.25),
                    disabledForegroundColor: Colors.white38,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                )
                : OutlinedButton.icon(
                  onPressed: onPressed,
                  icon: Icon(icon, size: 18),
                  label: Text(
                    label.toUpperCase(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: BorderSide(color: accent.withValues(alpha: 0.6)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
      ),
    );
  }
}

class GameChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const GameChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color:
                selected
                    ? accent.withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? accent : Colors.white60,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyGameState extends StatelessWidget {
  final String title;
  final String body;
  final Color accent;

  const EmptyGameState({
    super.key,
    required this.title,
    required this.body,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return GamePanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.sports_esports_rounded, color: accent, size: 42),
          const SizedBox(height: 12),
          Text(title, style: GlassTextStyles.titleSmall),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: GlassTextStyles.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final label = icon == Icons.arrow_back_rounded ? 'Back' : 'Reset game';
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.white.withValues(alpha: 0.07),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, size: 19, color: Colors.white70),
            ),
          ),
        ),
      ),
    );
  }
}

String formatTime(int seconds) {
  final minutes = seconds ~/ 60;
  final remainder = seconds % 60;
  return '$minutes:${remainder.toString().padLeft(2, '0')}';
}
