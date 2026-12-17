import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colors.dart';

class GlassTextStyles {
  // Outfit is the Zenith suite font. Falls back to system if the
  // package can't reach Google Fonts at startup.
  static TextStyle _base({
    required double size,
    FontWeight weight = FontWeight.w500,
    double height = 1.2,
  }) {
    return GoogleFonts.outfit(
      fontSize: size,
      fontWeight: weight,
      color: GlassColors.textPrimary,
      height: height,
    );
  }

  static TextStyle titleLarge() =>
      _base(size: 22, weight: FontWeight.w700, height: 1.15);
  static TextStyle titleMedium() => _base(size: 18, weight: FontWeight.w600);
  static TextStyle titleSmall() => _base(size: 15, weight: FontWeight.w600);

  static TextStyle bodyLarge() => _base(size: 16);
  static TextStyle bodyMedium() => _base(size: 14);
  static TextStyle bodySmall() => _base(size: 12, height: 1.3);

  static TextStyle labelMedium() => _base(size: 13, weight: FontWeight.w600);
  static TextStyle labelSmall() => _base(size: 11, weight: FontWeight.w600);
}
