import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/text_styles.dart';

/// Pinned footer (DESIGN_LANGUAGE.md section 3.11):
/// ---  App Name  ·  vX.X  ---
class ZenithFooter extends StatelessWidget {
  final String appName;
  final String version;
  const ZenithFooter({
    super.key,
    required this.appName,
    this.version = '0.95 Beta',
  });

  @override
  Widget build(BuildContext context) {
    final tokens = zenithThemeOf(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Track(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '$appName  ·  v$version',
              style: GlassTextStyles.labelSmall.copyWith(
                color: tokens.textMuted,
              ),
            ),
          ),
          _Track(),
        ],
      ),
    );
  }
}

class _Track extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 14,
    height: 1,
    color: zenithThemeOf(context).colors.border,
  );
}
