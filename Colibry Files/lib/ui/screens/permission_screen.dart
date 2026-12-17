import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../services/file_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/animated_gradient_bg.dart';

class PermissionScreen extends StatefulWidget {
  final VoidCallback onGranted;
  final bool isRetry;

  const PermissionScreen({
    super.key,
    required this.onGranted,
    this.isRetry = false,
  });

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  bool _isLoading = false;
  String? _error;
  bool _showSettingsHint = false;

  Future<void> _requestPermission() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final granted = await FileService.requestStoragePermission();

    if (!mounted) return;

    if (granted) {
      widget.onGranted();
      return;
    }

    setState(() {
      _isLoading = false;
      _error = 'Permission denied. Please grant storage access to continue.';
      _showSettingsHint = true;
    });
  }

  Future<void> _openSettings() async {
    await FileService.openManageStorageSettings();
    if (!mounted) return;
    setState(() {
      _showSettingsHint = false;
    });
  }

  Future<void> _checkPermission() async {
    setState(() {
      _isLoading = true;
    });

    final granted = await FileService.hasStoragePermission();
    if (!mounted) return;
    if (granted) {
      widget.onGranted();
      return;
    }

    setState(() {
      _isLoading = false;
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.isRetry) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkPermission());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = GlassColors.themes['Midnight Aurora']!;

    return AnimatedGradientBg(
      theme: theme,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.gradientPrimaryToSecondary() == null
                                ? theme.primary
                                : null,
                            gradient: theme.gradientPrimaryToSecondary() == null
                                ? null
                                : LinearGradient(
                                    colors: [theme.primary, theme.secondary],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                            boxShadow: [
                              BoxShadow(
                                color: theme.secondary.withValues(alpha: 0.4),
                                blurRadius: 28,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(
                            LucideIcons.folderOpen,
                            color: Colors.white,
                            size: 44,
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 600.ms)
                        .scale(begin: const Offset(0.7, 0.7)),
                    const SizedBox(height: 24),
                    Text(
                      'COLIBRY FILES',
                      style: GlassTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.0,
                        color: GlassColors.textPrimary,
                      ),
                    ).animate().fadeIn(duration: 600.ms, delay: 100.ms),
                    const SizedBox(height: 12),
                    Text(
                      'Storage Access Required',
                      style: GlassTextStyles.titleSmall.copyWith(
                        color: theme.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ).animate().fadeIn(duration: 600.ms, delay: 200.ms),
                    const SizedBox(height: 12),
                    Text(
                      'Files needs access to your device storage to browse, manage, and organize your files and folders.',
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: GlassColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ).animate().fadeIn(duration: 600.ms, delay: 300.ms),
                    const SizedBox(height: 28),
                    GlassContainer(
                          borderRadius: 18,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              _permissionRow(
                                LucideIcons.folder,
                                'Browse folders & files',
                                theme,
                              ),
                              const SizedBox(height: 12),
                              _permissionRow(
                                LucideIcons.copy,
                                'Copy, move & delete',
                                theme,
                              ),
                              const SizedBox(height: 12),
                              _permissionRow(
                                LucideIcons.archive,
                                'Compress & extract',
                                theme,
                              ),
                              const SizedBox(height: 12),
                              _permissionRow(
                                LucideIcons.search,
                                'Search your files',
                                theme,
                              ),
                            ],
                          ),
                        )
                        .animate()
                        .fadeIn(duration: 600.ms, delay: 400.ms)
                        .slideY(begin: 0.1),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: GlassColors.accentPink.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: GlassColors.accentPink.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.alertTriangle,
                              size: 16,
                              color: GlassColors.accentPink,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: GlassTextStyles.bodySmall.copyWith(
                                  color: GlassColors.accentPink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 300.ms),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _requestPermission,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          minimumSize: const Size(0, 52),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: GlassColors.textPrimary,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                'GRANT ACCESS',
                                style: GlassTextStyles.bodyMedium.copyWith(
                                  color: GlassColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                      ),
                    ).animate().fadeIn(duration: 600.ms, delay: 500.ms),
                    if (_showSettingsHint) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _openSettings,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: theme.primary.withValues(alpha: 0.6),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            minimumSize: const Size(0, 52),
                          ),
                          child: Text(
                            'OPEN APP SETTINGS',
                            style: GlassTextStyles.bodyMedium.copyWith(
                              color: theme.secondary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'Files  ·  v0.95 Beta',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: GlassColors.textMuted,
                        fontSize: 10,
                        letterSpacing: 1.0,
                      ),
                    ).animate().fadeIn(duration: 600.ms, delay: 700.ms),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _permissionRow(IconData icon, String label, ZenithThemeColors theme) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: theme.secondary.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: theme.secondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textPrimary,
            ),
          ),
        ),
        Icon(
          LucideIcons.check,
          size: 16,
          color: theme.secondary.withValues(alpha: 0.6),
        ),
      ],
    );
  }
}
