import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../core/theme/glass_colors.dart';
import '../core/theme/zenith_theme.dart';
import '../providers/converter_provider.dart';
import '../services/settings_service.dart';
import '../models/conversion_job.dart';
import '../models/track_info.dart';
import 'settings_sheet.dart';
import 'widgets/glass_card.dart';
import 'widgets/link_input_field.dart';
import 'widgets/progress_card.dart';
import 'widgets/result_card.dart';
import 'widgets/track_list_tile.dart';
import 'widgets/failed_job_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();
  String? _lastShownError;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _maybeShowErrorSnackBar(ConverterProvider provider) {
    final msg = provider.errorMessage;
    if (msg == null) {
      _lastShownError = null;
      return;
    }
    if (_lastShownError == msg) return;
    _lastShownError = msg;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(msg, maxLines: 4, overflow: TextOverflow.ellipsis),
          backgroundColor: GlassColors.accentPink.withValues(alpha: 0.95),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ZenithTheme.of(context);
    final provider = context.watch<ConverterProvider>();

    _maybeShowErrorSnackBar(provider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(theme, provider),
            Expanded(child: _buildContent(provider, theme)),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(ZenithTheme theme, ConverterProvider provider) {
    final codecStatus =
        provider.ffmpegInfoLoading || !provider.formatCapabilities.known
        ? 'Checking codec support'
        : '${provider.formatCapabilities.supportedCount} formats ready';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: theme.colors.primary,
              gradient: theme.colors.gradientPrimaryToSecondary(),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              LucideIcons.zap,
              size: 20,
              color: GlassColors.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Converter',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: theme.colors.primary,
                    letterSpacing: 0.8,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: GlassColors.accentMint,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: GlassColors.accentMint.withValues(
                              alpha: 0.6,
                            ),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        codecStatus,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                          color: GlassColors.accentMint,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (provider.isLoading || provider.isConverting)
            IconButton(
              onPressed: () => provider.cancel(),
              icon: Icon(
                LucideIcons.square,
                size: 18,
                color: theme.colors.secondary,
              ),
              tooltip: 'Cancel operation',
            ),
          if (provider.jobs.isNotEmpty &&
              !provider.isConverting &&
              !provider.isLoading)
            IconButton(
              onPressed: () => provider.reset(),
              icon: Icon(
                LucideIcons.x,
                size: 18,
                color: theme.colors.secondary,
              ),
            ),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              shape: BoxShape.circle,
              border: Border.all(color: GlassColors.glassBorder, width: 0.5),
            ),
            child: IconButton(
              onPressed: () => SettingsSheet.show(context),
              icon: Icon(
                LucideIcons.settings,
                size: 18,
                color: theme.colors.secondary,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(ConverterProvider provider, ZenithTheme theme) {
    if (provider.isLoading) {
      return _buildLoadingState(provider, theme);
    }

    final hasResults = provider.jobs.any(
      (j) => j.status == ConversionStatus.completed,
    );
    final hasError = provider.errorMessage != null;

    if (provider.jobs.isEmpty) {
      return _buildEmptyState(provider, theme, hasError: hasError);
    }

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        _buildInputArea(provider, theme),
        const SizedBox(height: 16),
        if (provider.playlistInfo != null)
          _buildPlaylistHeader(provider, theme),
        if (provider.singleTrackInfo != null)
          _buildTrackInfoCard(provider.singleTrackInfo!, theme),
        const SizedBox(height: 12),
        if (!hasResults && !provider.isConverting)
          _buildPreConversionView(provider, theme),
        if (hasError) _buildErrorCard(provider.errorMessage!, theme),
        if (provider.isConverting || hasResults) _buildJobsList(provider),
        if (hasResults) _buildCompletedSummary(provider, theme),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildLoadingState(ConverterProvider provider, ZenithTheme theme) {
    final text = provider.isPlaylist && provider.playlistLoadCount > 0
        ? 'Loading playlist...\n${provider.playlistLoadCount} tracks found'
        : 'Analyzing link...';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: theme.colors.secondary),
          const SizedBox(height: 16),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: GlassColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    ConverterProvider provider,
    ZenithTheme theme, {
    bool hasError = false,
  }) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        const SizedBox(height: 40),
        _buildInputArea(provider, theme),
        if (hasError) ...[
          const SizedBox(height: 20),
          _buildErrorCard(provider.errorMessage!, theme, prominent: true),
        ],
        if (!hasError) const SizedBox(height: 60),
        if (!hasError)
          Icon(
            LucideIcons.music,
            size: 64,
            color: theme.colors.secondary.withValues(alpha: 0.3),
          ).animate().fadeIn(duration: 600.ms),
        if (!hasError) const SizedBox(height: 16),
        if (!hasError)
          Text(
            'Paste a YouTube or YouTube Music link\nto convert songs to your chosen format',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: GlassColors.textSecondary.withValues(alpha: 0.6),
              height: 1.5,
            ),
          ).animate().fadeIn(duration: 600.ms, delay: 200.ms),
        if (!hasError) const SizedBox(height: 40),
        if (!hasError)
          _buildFeaturesSection(
            theme,
          ).animate().fadeIn(duration: 600.ms, delay: 400.ms),
        if (hasError) const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildFeaturesSection(ZenithTheme theme) {
    final settings = context.read<SettingsService>();
    final fmt = settings.format;
    final features = [
      (LucideIcons.youtube, 'YouTube / Music links'),
      (LucideIcons.listMusic, 'Playlists & singles'),
      (LucideIcons.fileAudio, fmt.label),
      (LucideIcons.disc, 'Cover art + metadata'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: features.map((f) {
        return GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          borderRadius: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(f.$1, size: 14, color: theme.colors.secondary),
              const SizedBox(width: 8),
              Text(
                f.$2,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: GlassColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInputArea(ConverterProvider provider, ZenithTheme theme) {
    return LinkInputField(
      onSubmit: (url) => provider.analyzeUrl(url),
      onChanged: (_) => provider.onInputChanged(),
      isLoading: provider.isLoading || provider.isConverting,
    );
  }

  Widget _buildPlaylistHeader(ConverterProvider provider, ZenithTheme theme) {
    final playlist = provider.playlistInfo!;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              playlist.thumbnailUrl,
              width: 60,
              height: 60,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.listMusic,
                  size: 24,
                  color: theme.colors.secondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  playlist.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: GlassColors.textPrimary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'Playlist - ${playlist.author}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: GlassColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${playlist.totalTracks} tracks',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackInfoCard(TrackInfo track, ZenithTheme theme) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              track.thumbnailUrl,
              width: 60,
              height: 60,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.music,
                  size: 24,
                  color: theme.colors.secondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: GlassColors.textPrimary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  track.author,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: GlassColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  track.durationFormatted,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreConversionView(
    ConverterProvider provider,
    ZenithTheme theme,
  ) {
    if (provider.isPlaylist && provider.playlistInfo != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'TRACKS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: theme.colors.secondary,
              ),
            ),
          ),
          ...provider.jobs.map((job) {
            return TrackListTile(
              track: job.track,
              index: job.index,
              total: job.total,
            );
          }),
          const SizedBox(height: 16),
          _buildConvertButton(provider, theme),
        ],
      );
    }

    return _buildConvertButton(provider, theme);
  }

  Widget _buildConvertButton(ConverterProvider provider, ZenithTheme theme) {
    final fmt = provider.selectedFormat;
    final ext = fmt.ext.toUpperCase();
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: provider.isConverting
            ? null
            : () => provider.startConversion(),
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.colors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          disabledBackgroundColor: theme.colors.primary.withValues(alpha: 0.3),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              LucideIcons.download,
              size: 16,
              color: GlassColors.textPrimary,
            ),
            const SizedBox(width: 8),
            Text(
              'CONVERT TO $ext',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: GlassColors.textPrimary,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 400.ms);
  }

  Widget _buildErrorCard(
    String message,
    ZenithTheme theme, {
    bool prominent = false,
  }) {
    final iconSize = prominent ? 22.0 : 18.0;
    final padding = prominent
        ? const EdgeInsets.all(16)
        : const EdgeInsets.all(14);
    final titleStyle = TextStyle(
      fontSize: prominent ? 13 : 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.0,
      color: GlassColors.accentPink,
    );
    final bodyStyle = TextStyle(
      fontSize: prominent ? 13 : 12,
      fontWeight: FontWeight.w400,
      color: GlassColors.textPrimary.withValues(alpha: 0.9),
      height: 1.4,
    );
    return Container(
      decoration: BoxDecoration(
        color: GlassColors.accentPink.withValues(
          alpha: prominent ? 0.12 : 0.08,
        ),
        borderRadius: BorderRadius.circular(prominent ? 14 : 12),
        border: Border.all(
          color: GlassColors.accentPink.withValues(
            alpha: prominent ? 0.55 : 0.3,
          ),
          width: prominent ? 1.0 : 0.5,
        ),
      ),
      child: Padding(
        padding: padding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              prominent ? LucideIcons.alertTriangle : LucideIcons.x,
              size: iconSize,
              color: GlassColors.accentPink,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (prominent) ...[
                    Text('COULDN\'T ANALYZE LINK', style: titleStyle),
                    const SizedBox(height: 6),
                  ],
                  SelectableText(
                    message,
                    style: bodyStyle,
                    maxLines: prominent ? null : 3,
                  ),
                  if (prominent) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Check the URL and try again. Make sure it is a public YouTube or YouTube Music link.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: GlassColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobsList(ConverterProvider provider) {
    final activeJobs = provider.jobs
        .where(
          (j) =>
              j.status == ConversionStatus.downloading ||
              j.status == ConversionStatus.converting,
        )
        .toList();

    final completedJobs = provider.jobs
        .where((j) => j.status == ConversionStatus.completed)
        .toList();

    final failedJobs = provider.jobs
        .where((j) => j.status == ConversionStatus.failed)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (activeJobs.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
            child: Text(
              'CONVERTING',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: ZenithTheme.of(context).colors.primary,
              ),
            ),
          ),
          ...activeJobs.map(
            (j) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ProgressCard(job: j),
            ),
          ),
        ],
        if (completedJobs.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
            child: Text(
              'COMPLETED',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: GlassColors.accentMint,
              ),
            ),
          ),
          ...completedJobs.map(
            (j) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ResultCard(
                job: j,
                format: j.outputFormat ?? provider.selectedFormat,
              ),
            ),
          ),
        ],
        if (failedJobs.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
            child: Text(
              'FAILED',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: GlassColors.accentPink,
              ),
            ),
          ),
          ...failedJobs.map(
            (j) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FailedJobCard(job: j),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: ElevatedButton.icon(
              onPressed: () => provider.retryFailed(),
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: const Text(
                'RETRY FAILED',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: GlassColors.accentPink.withValues(alpha: 0.12),
                foregroundColor: GlassColors.accentPink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: GlassColors.accentPink.withValues(alpha: 0.4),
                    width: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCompletedSummary(ConverterProvider provider, ZenithTheme theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 44,
              child: ElevatedButton(
                onPressed: () => provider.reset(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: GlassColors.glassWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: GlassColors.glassBorder,
                      width: 0.5,
                    ),
                  ),
                ),
                child: const Text(
                  'CONVERT MORE',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: GlassColors.textSecondary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 44,
              child: ElevatedButton(
                onPressed: () {
                  final completed = provider.jobs
                      .where((j) => j.status == ConversionStatus.completed)
                      .toList();
                  if (completed.isNotEmpty) {
                    // Already handled in ResultCard individual buttons
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  '${provider.completedCount}/${provider.jobs.length} DONE',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: GlassColors.textPrimary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms);
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(width: 14, height: 1, color: GlassColors.glassBorder),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Converter  ·  v0.95 Beta',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: GlassColors.textMuted,
              ),
            ),
          ),
          Container(width: 14, height: 1, color: GlassColors.glassBorder),
        ],
      ),
    );
  }
}
