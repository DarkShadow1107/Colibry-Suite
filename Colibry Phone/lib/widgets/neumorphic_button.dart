import 'package:flutter/material.dart';

class NeumorphicButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final double borderRadius;
  final bool isCircle;
  final EdgeInsetsGeometry? padding;

  const NeumorphicButton({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.color,
    this.borderRadius = 16,
    this.isCircle = false,
    this.padding,
  });

  @override
  State<NeumorphicButton> createState() => _NeumorphicButtonState();
}

class _NeumorphicButtonState extends State<NeumorphicButton> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius:
            widget.isCircle ? null : BorderRadius.circular(widget.borderRadius),
        color:
            widget.color ??
            (isDark ? Colors.white.withAlpha(15) : Colors.black.withAlpha(10)),
        border: Border.all(
          color:
              isDark ? Colors.white.withAlpha(15) : Colors.black.withAlpha(15),
          width: 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        shape:
            widget.isCircle
                ? const CircleBorder()
                : RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                ),
        child: InkWell(
          customBorder:
              widget.isCircle
                  ? const CircleBorder()
                  : RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                  ),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: Padding(
            padding: widget.padding ?? EdgeInsets.zero,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
