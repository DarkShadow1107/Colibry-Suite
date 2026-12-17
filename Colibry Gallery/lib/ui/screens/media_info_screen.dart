import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/exif_metadata.dart';
import '../../models/media_item.dart';
import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/exif_service.dart';
import '../../services/image_preview_service.dart';
import '../../services/native_media_service.dart';
import '../../services/original_bytes_cache.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/cached_asset_image.dart';
import '../widgets/dominant_colors_widget.dart';
import '../widgets/glass_container.dart';
import '../widgets/histogram_widget.dart';
import 'edit_screen.dart';

class MediaInfoScreen extends StatefulWidget {
  final MediaItem media;
  const MediaInfoScreen({super.key, required this.media});

  @override
  State<MediaInfoScreen> createState() => _MediaInfoScreenState();
}

class _MediaInfoScreenState extends State<MediaInfoScreen> {
  bool _exifLoading = false;
  ExifMetadata? _exif;
  HistogramData? _histogram;
  List<DominantColor> _dominantColors = const [];

  @override
  void initState() {
    super.initState();
    _exif = widget.media.exif ?? const ExifMetadata();
    _histogram = widget.media.histogram;
    if (widget.media.exif == null || widget.media.histogram == null) {
      _loadExif();
    }
  }

  Future<void> _loadExif() async {
    if (_exifLoading) return;
    if (mounted) {
      setState(() => _exifLoading = true);
    }

    try {
      ExifMetadata? exif = widget.media.exif;
      HistogramData? hist = widget.media.histogram;
      List<DominantColor> colors = const [];

      if (widget.media.type == MediaType.image) {
        final key = 'original:${widget.media.id}:${widget.media.type.name}';
        final bytes = await OriginalBytesCache.instance.getOrLoad(
          key,
          () => context.read<GalleryProvider>().service.getOriginalBytes(
            widget.media.id,
          ),
        );

        if (bytes != null && bytes.isNotEmpty) {
          // EXIF parsing reads the metadata stream. The expensive pixel work
          // is intentionally performed against a bounded sample instead of
          // the full-resolution original.
          exif ??= await ExifService.instance.readFromBytes(bytes);
          final sample =
              await ImagePreviewService.downscaleForAnalysis(bytes) ?? bytes;
          hist ??= await ExifService.instance.computeHistogram(sample);
          colors = await ExifService.instance.computeDominantColors(sample);
        }
      }

      if (!mounted) return;
      setState(() {
        _exif = exif ?? const ExifMetadata();
        _histogram = hist ?? HistogramData.empty;
        _dominantColors = colors;
        _exifLoading = false;
        widget.media.exif = exif;
        widget.media.histogram = hist;
      });
    } catch (e) {
      debugPrint('EXIF load failed: $e');
      if (!mounted) return;
      setState(() => _exifLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 520
            ? 520.0
            : constraints.maxWidth;
        return Center(
          child: SizedBox(
            width: maxWidth,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(
                  children: [
                    _buildHeader(theme, context),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildPreview(theme),
                            const SizedBox(height: 16),
                            _buildDeviceHero(theme),
                            const SizedBox(height: 12),
                            _buildFileSection(theme),
                            const SizedBox(height: 12),
                            _buildImagePropertiesSection(theme),
                            if (widget.media.type == MediaType.image) ...[
                              const SizedBox(height: 12),
                              _buildCameraSection(theme),
                              const SizedBox(height: 12),
                              _buildLensSection(theme),
                              const SizedBox(height: 12),
                              _buildExposureSection(theme),
                              const SizedBox(height: 12),
                              _buildLightSection(theme),
                              const SizedBox(height: 12),
                              _buildColorSection(theme),
                              const SizedBox(height: 12),
                              _buildRawExifSection(theme),
                              const SizedBox(height: 12),
                            ],
                            if (widget.media.type == MediaType.video) ...[
                              const SizedBox(height: 12),
                              _buildVideoSection(theme),
                            ],
                            if (widget.media.type == MediaType.image) ...[
                              const SizedBox(height: 12),
                              _buildLocationSection(theme),
                            ],
                            const SizedBox(height: 16),
                            _buildActions(theme, context),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ZenithThemeColors theme, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              LucideIcons.arrowLeft,
              size: 20,
              color: theme.secondary,
            ),
          ),
          const SizedBox(width: 12),
          Icon(LucideIcons.info, size: 20, color: theme.secondary),
          const SizedBox(width: 10),
          Text(
            'MEDIA INFO',
            style: GlassTextStyles.titleSmall.copyWith(
              color: theme.secondary,
              letterSpacing: 1.5,
              fontSize: 15,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: _loadExif,
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            color: theme.secondary,
            tooltip: 'Reload metadata',
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1);
  }

  Widget _buildPreview(ZenithThemeColors theme) {
    return GlassContainer(
      padding: EdgeInsets.zero,
      borderRadius: 16,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 240,
          width: double.infinity,
          child: CachedAssetImage(
            assetId: widget.media.id,
            width: 480,
            height: 480,
            quality: 80,
            fit: BoxFit.cover,
          ),
        ),
      ),
    ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.05);
  }

  /// Big "what took this photo" card at the top of the page.
  Widget _buildDeviceHero(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    final hasDevice = exif.fullDeviceName.isNotEmpty;
    final hasLens = exif.fullLensName.isNotEmpty;
    if (!hasDevice && !hasLens) return const SizedBox.shrink();
    return GlassContainer(
      padding: const EdgeInsets.all(18),
      borderRadius: 16,
      borderColor: theme.primary.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.camera, size: 18, color: theme.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  exif.fullDeviceName.isEmpty
                      ? 'Unknown device'
                      : exif.fullDeviceName,
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: GlassColors.textPrimary,
                    fontSize: 16,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (hasLens) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  LucideIcons.aperture,
                  size: 14,
                  color: GlassColors.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    exif.fullLensName,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.textSecondary,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          if (exif.hasExposure) ...[
            const SizedBox(height: 10),
            Row(
              children:
                  [
                      if (exif.aperture.isNotEmpty)
                        _Pill(LucideIcons.circle, exif.aperture),
                      if (exif.shutterSpeed.isNotEmpty)
                        _Pill(LucideIcons.timer, exif.shutterSpeed),
                      if (exif.iso != null)
                        _Pill(LucideIcons.sun, 'ISO ${exif.iso}'),
                      if (exif.focalLength.isNotEmpty)
                        _Pill(LucideIcons.moveDiagonal, exif.focalLength),
                    ].expand((w) sync* {
                      yield w;
                      yield const SizedBox(width: 6);
                    }).toList()
                    ..removeLast(),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _buildFileSection(ZenithThemeColors theme) {
    final m = widget.media;
    final rows = <_InfoRow>[
      _InfoRow(LucideIcons.fileText, 'Filename', m.name),
      _InfoRow(LucideIcons.folder, 'Extension', '.${m.extension}'),
      _InfoRow(LucideIcons.hardDrive, 'Size', m.formattedSize),
      _InfoRow(LucideIcons.maximize2, 'Dimensions', '${m.width} × ${m.height}'),
      if (m.width > 0 && m.height > 0)
        _InfoRow(
          LucideIcons.ruler,
          'Megapixels',
          '${_megapixels(m.width, m.height).toStringAsFixed(2)} MP',
        ),
      if (m.width > 0 && m.height > 0)
        _InfoRow(
          LucideIcons.scanLine,
          'Aspect Ratio',
          _aspectRatio(m.width, m.height),
        ),
      _InfoRow(LucideIcons.calendar, 'Created', _formatDate(m.createdAt)),
      _InfoRow(LucideIcons.clock, 'Modified', _formatDate(m.modifiedDate)),
      _InfoRow(LucideIcons.tag, 'Type', m.type.name.toUpperCase()),
    ];

    if (m.mimeType.isNotEmpty) {
      rows.add(_InfoRow(LucideIcons.fileType, 'MIME', m.mimeType));
    }
    if (m.path.isNotEmpty) {
      rows.add(_InfoRow(LucideIcons.folderOpen, 'Path', m.path));
    }
    if (m.type == MediaType.video && m.duration > 0) {
      rows.add(_InfoRow(LucideIcons.timer, 'Duration', m.formattedDuration));
    }

    return _buildSection(
      theme,
      LucideIcons.file,
      'FILE',
      rows,
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.05);
  }

  Widget _buildImagePropertiesSection(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    final rows = <_InfoRow>[
      if (exif.exifImageWidth != null && exif.exifImageHeight != null)
        _InfoRow(
          LucideIcons.ruler,
          'EXIF Resolution',
          '${exif.exifImageWidth} × ${exif.exifImageHeight}',
        )
      else if (exif.pixelWidth != null && exif.pixelHeight != null)
        _InfoRow(
          LucideIcons.ruler,
          'Pixel Resolution',
          '${exif.pixelWidth!.toInt()} × ${exif.pixelHeight!.toInt()}',
        ),
      if (exif.xResolution != null && exif.yResolution != null)
        _InfoRow(
          LucideIcons.scan,
          'Print Resolution',
          '${exif.xResolution!.toStringAsFixed(1)} × '
              '${exif.yResolution!.toStringAsFixed(1)} ${exif.resolutionUnitDescription}',
        ),
      if (exif.resolutionUnitDescription.isNotEmpty && exif.xResolution == null)
        _InfoRow(
          LucideIcons.scan,
          'Resolution Unit',
          exif.resolutionUnitDescription,
        ),
      if (exif.bitsPerSample != null)
        _InfoRow(
          LucideIcons.binary,
          'Bits per Sample',
          exif.bitsPerSample!.toString(),
        ),
      if (exif.samplesPerPixel != null)
        _InfoRow(
          LucideIcons.layers,
          'Samples per Pixel',
          exif.samplesPerPixel!.toString(),
        ),
      if (exif.photometricInterpretation != null)
        _InfoRow(
          LucideIcons.eye,
          'Photometric',
          exif.photometricInterpretation.toString(),
        ),
      if (exif.orientationDescription.isNotEmpty)
        _InfoRow(
          LucideIcons.rotateCw,
          'Orientation',
          exif.orientationDescription,
        ),
      if (exif.fileSource.isNotEmpty)
        _InfoRow(LucideIcons.archive, 'File Source', exif.fileSource),
      if (exif.imageType.isNotEmpty)
        _InfoRow(LucideIcons.image, 'Image Type', exif.imageType),
      if (exif.yCbCrPositioning.isNotEmpty)
        _InfoRow(
          LucideIcons.crosshair,
          'YCbCr Positioning',
          exif.yCbCrPositioning,
        ),
      if (exif.profileName.isNotEmpty)
        _InfoRow(LucideIcons.bookmark, 'ICC Profile', exif.profileName),
      if (exif.profileVersion.isNotEmpty)
        _InfoRow(LucideIcons.code, 'Profile Version', exif.profileVersion),
      if (exif.interopIndex.isNotEmpty)
        _InfoRow(LucideIcons.link, 'Interop Index', exif.interopIndex),
      if (exif.interopVersion.isNotEmpty)
        _InfoRow(LucideIcons.code, 'Interop Version', exif.interopVersion),
    ];

    if (rows.isEmpty) return const SizedBox.shrink();
    return _buildSection(
      theme,
      LucideIcons.scan,
      'IMAGE PROPERTIES',
      rows,
    ).animate().fadeIn(delay: 220.ms).slideY(begin: 0.05);
  }

  Widget _buildCameraSection(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    final rows = <_InfoRow>[
      if (exif.bodySerialNumber.isNotEmpty)
        _InfoRow(LucideIcons.hash, 'Body S/N', exif.bodySerialNumber),
      if (exif.cameraOwnerName.isNotEmpty)
        _InfoRow(LucideIcons.user, 'Owner', exif.cameraOwnerName),
      if (exif.firmwareVersion.isNotEmpty)
        _InfoRow(LucideIcons.cpu, 'Firmware', exif.firmwareVersion),
      if (exif.software.isNotEmpty)
        _InfoRow(LucideIcons.code, 'Software', exif.software),
      if (exif.artist.isNotEmpty)
        _InfoRow(LucideIcons.userCheck, 'Artist', exif.artist),
      if (exif.copyright.isNotEmpty)
        _InfoRow(LucideIcons.copyright, 'Copyright', exif.copyright),
      if (exif.dateTimeOriginal.isNotEmpty)
        _InfoRow(
          LucideIcons.calendarDays,
          'Date Taken',
          _formatExifDate(exif.dateTimeOriginal),
        )
      else if (exif.dateTime.isNotEmpty)
        _InfoRow(
          LucideIcons.calendarDays,
          'Date',
          _formatExifDate(exif.dateTime),
        ),
      if (exif.dateTimeDigitized.isNotEmpty)
        _InfoRow(
          LucideIcons.calendarPlus,
          'Digitized',
          _formatExifDate(exif.dateTimeDigitized),
        ),
      if (exif.subSecTimeOriginal.isNotEmpty)
        _InfoRow(LucideIcons.timer, 'Sub-second', exif.subSecTimeOriginal),
      if (exif.offsetTimeOriginal.isNotEmpty)
        _InfoRow(LucideIcons.clock, 'Timezone Offset', exif.offsetTimeOriginal),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return _buildSection(
      theme,
      LucideIcons.camera,
      'CAMERA',
      rows,
    ).animate().fadeIn(delay: 250.ms).slideY(begin: 0.05);
  }

  Widget _buildLensSection(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    final rows = <_InfoRow>[
      if (exif.lensModel.isNotEmpty)
        _InfoRow(LucideIcons.aperture, 'Model', exif.lensModel),
      if (exif.lensMake.isNotEmpty)
        _InfoRow(LucideIcons.tag, 'Make', exif.lensMake),
      if (exif.lensSerialNumber.isNotEmpty)
        _InfoRow(LucideIcons.hash, 'Serial', exif.lensSerialNumber),
      if (exif.lensSpecification.isNotEmpty)
        _InfoRow(LucideIcons.sliders, 'Spec', exif.lensSpecification),
      if (exif.focalLength.isNotEmpty)
        _InfoRow(LucideIcons.moveDiagonal, 'Focal Length', exif.focalLength),
      if (exif.focalLength35mm != null)
        _InfoRow(
          LucideIcons.ruler,
          '35mm Equivalent',
          '${exif.focalLength35mm}mm',
        ),
      if (exif.subjectDistance.isNotEmpty)
        _InfoRow(LucideIcons.target, 'Subject Distance', exif.subjectDistance),
      if (exif.subjectDistanceRange.isNotEmpty)
        _InfoRow(LucideIcons.scan, 'Distance Range', exif.subjectDistanceRange),
      if (exif.digitalZoomRatio.isNotEmpty &&
          exif.digitalZoomRatio != '0/1' &&
          exif.digitalZoomRatio != '0')
        _InfoRow(
          LucideIcons.zoomIn,
          'Digital Zoom',
          '${exif.digitalZoomRatio}×',
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return _buildSection(
      theme,
      LucideIcons.aperture,
      'LENS',
      rows,
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.05);
  }

  Widget _buildExposureSection(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    final rows = <_InfoRow>[
      if (exif.iso != null)
        _InfoRow(LucideIcons.sun, 'ISO', exif.iso!.toString()),
      if (exif.isoExpansion != null && exif.isoExpansion != exif.iso)
        _InfoRow(
          LucideIcons.trendingUp,
          'Recommended ISO',
          exif.isoExpansion!.toString(),
        ),
      if (exif.shutterSpeed.isNotEmpty)
        _InfoRow(LucideIcons.timer, 'Shutter', exif.shutterSpeed),
      if (exif.aperture.isNotEmpty)
        _InfoRow(LucideIcons.circle, 'Aperture', exif.aperture),
      if (exif.exposureBias.isNotEmpty)
        _InfoRow(LucideIcons.gauge, 'EV Bias', exif.exposureBias),
      if (exif.exposureProgram.isNotEmpty)
        _InfoRow(LucideIcons.compass, 'Program', exif.exposureProgram),
      if (exif.exposureMode.isNotEmpty)
        _InfoRow(LucideIcons.toggleRight, 'Mode', exif.exposureMode),
      if (exif.meteringMode.isNotEmpty)
        _InfoRow(LucideIcons.eye, 'Metering', exif.meteringMode),
      if (exif.flashDescription.isNotEmpty)
        _InfoRow(LucideIcons.zap, 'Flash', exif.flashDescription),
      if (exif.flashEnergyText.isNotEmpty)
        _InfoRow(
          LucideIcons.battery,
          'Flash Energy',
          '${exif.flashEnergyText} BCPS',
        ),
      if (exif.focusModeDescription.isNotEmpty)
        _InfoRow(LucideIcons.focus, 'AF Mode', exif.focusModeDescription),
      if (exif.afPoint.isNotEmpty)
        _InfoRow(LucideIcons.crosshair, 'AF Point', exif.afPoint),
      if (exif.afPointsUsed != null)
        _InfoRow(
          LucideIcons.layers,
          'AF Points Used',
          exif.afPointsUsed!.toString(),
        ),
      if (exif.subjectArea.isNotEmpty)
        _InfoRow(LucideIcons.target, 'Subject Area', exif.subjectArea),
      if (exif.subjectLocation.isNotEmpty)
        _InfoRow(LucideIcons.mapPin, 'Subject Location', exif.subjectLocation),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return _buildSection(
      theme,
      LucideIcons.sun,
      'EXPOSURE',
      rows,
    ).animate().fadeIn(delay: 350.ms).slideY(begin: 0.05);
  }

  Widget _buildLightSection(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    final rows = <_InfoRow>[
      if (exif.whiteBalanceDescription.isNotEmpty)
        _InfoRow(
          LucideIcons.droplet,
          'White Balance',
          exif.whiteBalanceDescription,
        ),
      if (exif.lightSourceDescription.isNotEmpty)
        _InfoRow(
          LucideIcons.lightbulb,
          'Light Source',
          exif.lightSourceDescription,
        ),
      if (exif.sceneCaptureTypeDescription.isNotEmpty)
        _InfoRow(
          LucideIcons.image,
          'Scene Capture',
          exif.sceneCaptureTypeDescription,
        ),
      if (exif.sceneTypeDescription.isNotEmpty)
        _InfoRow(LucideIcons.frame, 'Scene Type', exif.sceneTypeDescription),
      if (exif.customRendered.isNotEmpty)
        _InfoRow(LucideIcons.sparkles, 'Custom Rendered', exif.customRendered),
      if (exif.gainControl.isNotEmpty)
        _InfoRow(LucideIcons.volume2, 'Gain Control', exif.gainControl),
      if (exif.contrast.isNotEmpty)
        _InfoRow(LucideIcons.contrast, 'Contrast', exif.contrast),
      if (exif.saturation.isNotEmpty)
        _InfoRow(LucideIcons.palette, 'Saturation', exif.saturation),
      if (exif.sharpness.isNotEmpty)
        _InfoRow(LucideIcons.zap, 'Sharpness', exif.sharpness),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return _buildSection(
      theme,
      LucideIcons.lightbulb,
      'LIGHT & COLOR',
      rows,
    ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.05);
  }

  Widget _buildColorSection(ZenithThemeColors theme) {
    final children = <Widget>[];
    final exif = _exif ?? const ExifMetadata();
    if (exif.colorSpaceDescription.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                LucideIcons.droplets,
                size: 13,
                color: GlassColors.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  'Color Space',
                  style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  exif.colorSpaceDescription,
                  style: GlassTextStyles.bodySmall.copyWith(
                    fontSize: 11,
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_dominantColors.isNotEmpty) {
      children.add(const SizedBox(height: 12));
      children.add(DominantColorsSection(colors: _dominantColors));
    }
    if (_histogram != null && !_histogram!.isEmpty) {
      children.add(const SizedBox(height: 12));
      children.add(HistogramSection(data: _histogram!));
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ).animate().fadeIn(delay: 450.ms).slideY(begin: 0.05);
  }

  Widget _buildLocationSection(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    if (!exif.hasGps) return const SizedBox.shrink();
    final lat = exif.gpsLatitude!;
    final lon = exif.gpsLongitude!;
    final rows = <_InfoRow>[
      _InfoRow(
        LucideIcons.mapPin,
        'Latitude',
        '${lat.toStringAsFixed(6)}° '
            '${lat >= 0 ? 'N' : 'S'}',
      ),
      _InfoRow(
        LucideIcons.mapPin,
        'Longitude',
        '${lon.toStringAsFixed(6)}° '
            '${lon >= 0 ? 'E' : 'W'}',
      ),
      if (exif.gpsAltitude != null)
        _InfoRow(
          LucideIcons.mountain,
          'Altitude',
          '${exif.gpsAltitude!.toStringAsFixed(1)} m '
              '${exif.gpsAltitudeRef == '1' ? 'below' : 'above'} sea',
        ),
      if (exif.gpsImgDirection.isNotEmpty)
        _InfoRow(LucideIcons.compass, 'Camera Direction', exif.gpsImgDirection),
      if (exif.gpsDestBearing.isNotEmpty)
        _InfoRow(LucideIcons.navigation, 'Bearing', exif.gpsDestBearing),
      if (exif.gpsDateStamp.isNotEmpty || exif.gpsTimeStamp.isNotEmpty)
        _InfoRow(
          LucideIcons.calendarClock,
          'GPS Time',
          '${exif.gpsDateStamp} ${exif.gpsTimeStamp}'.trim(),
        ),
      if (exif.gpsProcessingMethod.isNotEmpty)
        _InfoRow(LucideIcons.settings2, 'Method', exif.gpsProcessingMethod),
      if (exif.gpsAreaInformation.isNotEmpty)
        _InfoRow(LucideIcons.map, 'Area', exif.gpsAreaInformation),
    ];
    return _buildSection(
      theme,
      LucideIcons.map,
      'LOCATION',
      rows,
      trailing: GestureDetector(
        onTap: () => _openInMaps(lat, lon),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: theme.primary.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: theme.primary.withValues(alpha: 0.45),
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.externalLink, size: 12, color: theme.secondary),
              const SizedBox(width: 4),
              Text(
                'MAPS',
                style: GlassTextStyles.labelSmall.copyWith(
                  fontSize: 9,
                  color: theme.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(delay: 500.ms).slideY(begin: 0.05);
  }

  Future<void> _openInMaps(double lat, double lon) async {
    final uri = Uri.parse('geo:$lat,$lon?q=$lat,$lon');
    try {
      // share_plus can launch URIs that the system handles.
      await Share.shareUri(uri);
    } catch (e) {
      debugPrint('Open in maps failed: $e');
    }
  }

  Widget _buildVideoSection(ZenithThemeColors theme) {
    final m = widget.media;
    final rows = <_InfoRow>[
      _InfoRow(LucideIcons.monitor, 'Resolution', '${m.width}×${m.height}'),
      _InfoRow(LucideIcons.timer, 'Duration', m.formattedDuration),
      if (m.mimeType.isNotEmpty)
        _InfoRow(LucideIcons.fileType, 'Container', m.mimeType),
      if (m.path.isNotEmpty) _InfoRow(LucideIcons.folderOpen, 'Path', m.path),
    ];
    return _buildSection(
      theme,
      LucideIcons.video,
      'VIDEO',
      rows,
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.05);
  }

  Widget _buildRawExifSection(ZenithThemeColors theme) {
    final exif = _exif ?? const ExifMetadata();
    if (exif.rawTags.isEmpty) return const SizedBox.shrink();
    return _buildSection(
      theme,
      LucideIcons.terminal,
      'RAW TAGS (${exif.rawTags.length})',
      exif.rawTags
          .take(40)
          .map((t) => _InfoRow(LucideIcons.hash, t, '', monospace: true))
          .toList(),
    ).animate().fadeIn(delay: 600.ms).slideY(begin: 0.05);
  }

  Widget _buildSection(
    ZenithThemeColors theme,
    IconData icon,
    String title,
    List<_InfoRow> rows, {
    Widget? trailing,
  }) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: theme.secondary),
              const SizedBox(width: 8),
              Text(
                title,
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.2,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          ...rows.map((p) => _infoRowWidget(p, theme)),
        ],
      ),
    );
  }

  Widget _infoRowWidget(_InfoRow row, ZenithThemeColors theme) {
    if (row.value.isEmpty) {
      // Show monospace tag-name only
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(row.icon, size: 12, color: GlassColors.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                row.label,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  color: GlassColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(row.icon, size: 13, color: GlassColors.textMuted),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Text(
              row.label,
              style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              row.value,
              style: GlassTextStyles.bodySmall.copyWith(
                fontSize: 11,
                color: GlassColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.right,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(ZenithThemeColors theme, BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceEvenly,
      children: [
        _actionChip(LucideIcons.slidersHorizontal, 'Edit', theme.secondary, () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => EditScreen(media: widget.media)),
          );
        }),
        _actionChip(LucideIcons.share2, 'Share', theme.secondary, () async {
          final service = context.read<GalleryProvider>().service;
          File? file;
          try {
            file = await service.getFile(
              widget.media.id,
              isVideo: widget.media.type == MediaType.video,
            );
            if (file != null && file.existsSync()) {
              await Share.shareXFiles([
                XFile(file.path),
              ], text: widget.media.name);
            }
          } catch (e) {
            debugPrint('Share failed: $e');
          } finally {
            if (file != null) {
              await service.cleanupTempFile(file);
            }
          }
        }),
        _actionChip(
          LucideIcons.trash2,
          _canTrash ? 'Trash' : 'Delete',
          GlassColors.accentPink,
          () => _confirmDelete(theme),
        ),
        _actionChip(
          LucideIcons.heart,
          widget.media.isFavorite ? 'Unfav' : 'Fav',
          widget.media.isFavorite ? GlassColors.accentPink : theme.secondary,
          () {
            context.read<GalleryProvider>().toggleFavorite(widget.media.id);
            setState(() {});
          },
        ),
      ],
    ).animate().fadeIn(delay: 700.ms).slideY(begin: 0.05);
  }

  bool get _canTrash =>
      context.read<GalleryProvider>().supportsTrash &&
      NativeMediaService.canTrash(widget.media.id);

  Future<void> _confirmDelete(ZenithThemeColors theme) async {
    final gallery = context.read<GalleryProvider>();
    if (_canTrash) {
      try {
        final moved = await gallery.moveToTrash([widget.media.id]);
        if (mounted && moved) Navigator.pop(context);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Android could not move this item to Trash.'),
            ),
          );
        }
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        title: Text(
          'Delete this item?',
          style: GlassTextStyles.titleSmall.copyWith(
            color: GlassColors.accentPink,
          ),
        ),
        content: Text(
          '"${widget.media.name}" will be removed from the device.',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'DELETE',
              style: TextStyle(color: GlassColors.accentPink),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await gallery.deleteMediaById(widget.media.id);
    if (!mounted) return;
    if (result.allSucceeded) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to delete this item')),
      );
    }
  }

  Widget _actionChip(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: color.withValues(alpha: 0.3),
                width: 0.5,
              ),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GlassTextStyles.bodySmall.copyWith(
              fontSize: 9,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  double _megapixels(int w, int h) => (w * h) / 1000000.0;
  String _aspectRatio(int w, int h) {
    final r = w / h;
    if ((r - 1).abs() < 0.01) return '1:1 (square)';
    if ((r - 16 / 9).abs() < 0.05) return '16:9 (landscape)';
    if ((r - 9 / 16).abs() < 0.05) return '9:16 (portrait)';
    if ((r - 4 / 3).abs() < 0.05) return '4:3';
    if ((r - 3 / 2).abs() < 0.05) return '3:2';
    if ((r - 21 / 9).abs() < 0.1) return '21:9 (cinematic)';
    return '${r.toStringAsFixed(2)}:1';
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year} '
        'at ${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}:'
        '${date.second.toString().padLeft(2, '0')}';
  }

  String _formatExifDate(String raw) {
    if (raw.isEmpty) return '';
    final m = RegExp(
      r'^(\d{4}):(\d{2}):(\d{2}) (\d{2}):(\d{2}):(\d{2})',
    ).firstMatch(raw);
    if (m == null) return raw;
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final y = m.group(1);
    final mo = int.parse(m.group(2)!);
    final d = m.group(3);
    final h = m.group(4);
    final mi = m.group(5);
    final s = m.group(6);
    return '${months[mo - 1]} $d, $y at $h:$mi:$s';
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Pill(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: GlassColors.textMuted),
          const SizedBox(width: 4),
          Text(
            text,
            style: GlassTextStyles.bodySmall.copyWith(
              fontSize: 11,
              color: GlassColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow {
  final IconData icon;
  final String label;
  final String value;
  final bool monospace;
  _InfoRow(this.icon, this.label, this.value, {this.monospace = false});
}
