import 'package:flutter/material.dart';

/// A small wrapper that keeps an interactive control at the recommended
/// minimum touch size and adds a stable semantic label when supplied.
class ZenithTapTarget extends StatelessWidget {
  final Widget child;
  final String? semanticLabel;
  final String? tooltip;
  final bool enabled;
  final bool button;
  final double minWidth;
  final double minHeight;

  const ZenithTapTarget({
    super.key,
    required this.child,
    this.semanticLabel,
    this.tooltip,
    this.enabled = true,
    this.button = false,
    this.minWidth = 48,
    this.minHeight = 48,
  });

  @override
  Widget build(BuildContext context) {
    Widget result = ConstrainedBox(
      constraints: BoxConstraints(minWidth: minWidth, minHeight: minHeight),
      child: child,
    );

    if (semanticLabel != null || button) {
      result = Semantics(
        button: button,
        enabled: enabled,
        label: semanticLabel,
        child: result,
      );
    }
    if (tooltip != null && tooltip!.trim().isNotEmpty) {
      result = Tooltip(message: tooltip, child: result);
    }
    return result;
  }
}

/// Applies a tooltip only when a non-empty message is available.
Widget zenithTooltip(Widget child, {String? message}) {
  if (message == null || message.trim().isEmpty) return child;
  return Tooltip(message: message, child: child);
}
