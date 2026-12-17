import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../providers/theme_settings.dart';
import '../../../services/app_info.dart';
import '../../theme/colors.dart';
import '../../theme/text_styles.dart';
import '../../widgets/glass_container.dart';
import 'legal_page_scaffold.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    const info = AppInfo.current;

    return LegalPageScaffold(
      title: 'ABOUT',
      subtitle: 'Gallery',
      icon: LucideIcons.info,
      versionBadge: 'v${info.version} (${info.build})',
      sections: [
        const Section(
          icon: LucideIcons.image,
          heading: 'WHAT IS COLIBRY?',
          body: [
            'Gallery is a fast, glassmorphic photo and video gallery '
                'built for Android. It reads every image and video on your '
                'device — including the DCIM/Camera folder on phones that hide '
                'it from other apps — and surfaces full EXIF, GPS, RGBW '
                'histograms and dominant-colour analysis for each item.',
            'Everything you see is rendered locally on your device. There is '
                'no cloud sync, no analytics, no accounts, and no tracking.',
          ],
        ),
        const Section(
          icon: LucideIcons.zap,
          heading: 'WHY IT FEELS FAST',
          body: [
            '• The first scan caches the full library to a JSON file so the '
                'next launch shows your gallery instantly without a spinner.',
            '• Thumbnails are pre-loaded for the visible items before the '
                'grid paints its first frame.',
            '• Every grid item lives inside a RepaintBoundary so scrolling '
                'doesn\'t re-render the whole screen.',
            '• Widgets subscribe only to the exact properties they display '
                '(via context.select) so tapping a chip never rebuilds the '
                'header.',
          ],
        ),
        const Section(
          icon: LucideIcons.shield,
          heading: 'YOUR DATA, YOUR DEVICE',
          body: [
            'Gallery never uploads your photos. The "Full storage access" '
                'permission is only used to enumerate the on-disk DCIM/Camera '
                'tree on Android 11+ — files are not transmitted anywhere.',
            'You can revoke either permission at any time from Android '
                'Settings → Apps → Gallery → Permissions.',
          ],
        ),
        const Section(
          icon: LucideIcons.layers,
          heading: 'CREDITS',
          body: [
            'Built with Flutter and the open-source packages photo_manager, '
                'image, exif, video_player, share_plus, permission_handler, '
                'device_info_plus, provider, google_fonts and lucide_icons.',
            'Icons by Lucide (ISC license).',
          ],
        ),
        _buildAppInfoCard(theme, info),
      ],
    );
  }

  Widget _buildAppInfoCard(ZenithThemeColors theme, AppInfo info) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.package, size: 14, color: theme.secondary),
              const SizedBox(width: 8),
              Text(
                'APP INFO',
                style: GlassTextStyles.labelLarge.copyWith(
                  color: theme.secondary,
                  letterSpacing: 0.8,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _kv('Version', info.version, theme),
          _kv('Build', info.build, theme),
          _kv('Channel', info.channel, theme),
          _kv('Package', info.packageName, theme),
        ],
      ),
    );
  }

  Widget _kv(String k, String v, ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              k,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
                fontSize: 11,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
