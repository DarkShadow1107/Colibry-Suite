import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/browser_tab.dart';

class TabCard extends StatelessWidget {
  final BrowserTab tab;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;
  const TabCard({
    super.key,
    required this.tab,
    required this.isActive,
    required this.onTap,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final host = _hostOf(tab.url);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: isActive
                ? GlassColors.glassWhiteSelected
                : GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActive
                  ? GlassColors.accentCyan.withValues(alpha: 0.6)
                  : GlassColors.glassBorder,
              width: isActive ? 1.2 : 0.6,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    tab.isIncognito ? LucideIcons.eyeOff : LucideIcons.globe,
                    size: 12,
                    color: tab.isIncognito
                        ? GlassColors.accentPink
                        : GlassColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      host.isEmpty ? 'New tab' : host,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: tab.isIncognito
                            ? GlassColors.accentPink
                            : GlassColors.textMuted,
                        fontSize: 9,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  if (tab.isLoading)
                    const SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        valueColor: AlwaysStoppedAnimation<Color>(
                            GlassColors.textMuted),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: GlassColors.background,
                    borderRadius: BorderRadius.circular(8),
                    border:
                        Border.all(color: GlassColors.glassBorder, width: 0.5),
                  ),
                  alignment: Alignment.center,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(6.0),
                      child: Text(
                        tab.title.isEmpty ? 'Loading…' : tab.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: GlassColors.textSecondary,
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tab.title.isEmpty
                          ? (tab.url.isEmpty ? 'New tab' : tab.url)
                          : tab.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: GlassColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onClose,
                    child: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      child: const Icon(LucideIcons.x,
                          size: 12, color: GlassColors.textMuted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _hostOf(String url) {
    if (url.isEmpty) return '';
    try {
      return Uri.parse(url).host;
    } catch (_) {
      return '';
    }
  }
}
