import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../services/theme_colors.dart';

const double _sigma = 20.0;

Widget frostedOverlay({required Widget child, double sigma = _sigma}) {
  return ClipRRect(
    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    ),
  );
}

void showFrostedBottomSheet(
  BuildContext context, {
  required Widget Function(BuildContext) builder,
  bool isScrollControlled = false,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: isScrollControlled,
    builder: (ctx) {
      final colors = ctx.colors;
      return ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: _sigma, sigmaY: _sigma),
          child: Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: builder(ctx),
          ),
        ),
      );
    },
  );
}
