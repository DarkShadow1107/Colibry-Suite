import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/settings_service.dart';
import '../services/theme_colors.dart';

class RingtoneScreen extends StatefulWidget {
  const RingtoneScreen({super.key});

  @override
  State<RingtoneScreen> createState() => _RingtoneScreenState();
}

class _RingtoneScreenState extends State<RingtoneScreen> {
  static const _platform = MethodChannel('com.colibry.phone/dialer');

  String _selectedRingtone = 'Default (Pixel Sound)';
  bool _loadingSystem = false;
  String? _playingUri;
  final List<Map<String, String>> _systemRingtones = [
    {'name': 'Default (Pixel Sound)', 'uri': ''},
    {'name': 'Cosmic', 'uri': ''},
    {'name': 'Chimes', 'uri': ''},
    {'name': 'Digital Phone', 'uri': ''},
    {'name': 'Classic Ring', 'uri': ''},
    {'name': 'Flutter Tune', 'uri': ''},
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedSettings();
  }

  @override
  void dispose() {
    _stopPreview();
    super.dispose();
  }

  void _loadSavedSettings() {
    final savedName = settingsService.getRingtoneName();
    final savedUri = settingsService.getRingtoneUri();
    if (savedName != null) {
      setState(() {
        final exists = _systemRingtones.any((r) => r['name'] == savedName);
        if (!exists) {
          _systemRingtones.add({'name': savedName, 'uri': savedUri ?? ''});
        }
        _selectedRingtone = savedName;
      });
    }
  }

  Future<void> _loadSystemRingtones() async {
    setState(() => _loadingSystem = true);
    try {
      final result = await _platform.invokeMethod('getSystemRingtones');
      if (result != null && mounted) {
        final list = (result as List).cast<Map<dynamic, dynamic>>();
        setState(() {
          _systemRingtones.removeRange(0, _systemRingtones.length);
          for (final r in list) {
            _systemRingtones.add({
              'name': '${r['name']}',
              'uri': '${r['uri']}',
            });
          }
        });
      }
    } catch (e) {
      debugPrint('RingtoneScreen: Error loading system ringtones: $e');
    } finally {
      if (mounted) setState(() => _loadingSystem = false);
    }
  }

  Future<void> _syncUriToNative(String? uri) async {
    try {
      await _platform.invokeMethod('setCustomRingtoneUri', {'uri': uri ?? ''});
    } catch (e) {
      debugPrint('RingtoneScreen: Error syncing ringtone URI: $e');
    }
  }

  Future<void> _playPreview(String? uri) async {
    if (uri == null || uri.isEmpty) return;
    if (_playingUri == uri) {
      await _stopPreview();
      return;
    }
    await _stopPreview();
    setState(() => _playingUri = uri);
    try {
      await _platform.invokeMethod('playRingtonePreview', {'uri': uri});
    } catch (e) {
      debugPrint('RingtoneScreen: Error playing preview: $e');
      if (mounted) setState(() => _playingUri = null);
    }
  }

  Future<void> _stopPreview() async {
    setState(() => _playingUri = null);
    try {
      await _platform.invokeMethod('stopRingtonePreview');
    } catch (e) {
      debugPrint('RingtoneScreen: Error stopping preview: $e');
    }
  }

  Future<void> _pickCustomRingtone() async {
    bool granted = false;
    var status = await Permission.audio.request();
    if (status.isGranted) {
      granted = true;
    } else {
      var storageStatus = await Permission.storage.request();
      if (storageStatus.isGranted) {
        granted = true;
      }
    }

    if (!granted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Storage/Audio permission denied'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
    );

    if (result == null) return;
    final path = result.files.single.path;
    final name = result.files.single.name;

    if (path == null) return;
    if (!mounted) return;

    setState(() {
      final exists = _systemRingtones.any((r) => r['name'] == name);
      if (!exists) {
        _systemRingtones.add({'name': name, 'uri': path});
      }
      _selectedRingtone = name;
    });

    await settingsService.setRingtoneUri(path);
    await settingsService.setRingtoneName(name);
    await _syncUriToNative(path);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ringtone imported and saved')),
    );
  }

  Future<void> _deleteRingtone(String name) async {
    setState(() {
      _systemRingtones.removeWhere((r) => r['name'] == name);
      if (_selectedRingtone == name) {
        _selectedRingtone = 'Default (Pixel Sound)';
        settingsService.clearRingtone();
        _syncUriToNative(null);
      }
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Ringtone "$name" removed')));
  }

  Future<void> _selectRingtone(String name, String? uri, bool isDefault) async {
    setState(() => _selectedRingtone = name);
    if (isDefault) {
      await settingsService.clearRingtone();
      await settingsService.setRingtoneName(name);
      await _syncUriToNative(null);
    } else {
      await settingsService.setRingtoneUri(uri ?? '');
      await settingsService.setRingtoneName(name);
      await _syncUriToNative(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final defaultRingtones =
        _systemRingtones.where((r) => r['uri']!.isEmpty).toList();
    final customRingtones =
        _systemRingtones.where((r) => r['uri']!.isNotEmpty).toList();

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Phone Ringtone',
          style: TextStyle(color: colors.textPrimary),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.glassOverlay,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.arrow_back, size: 20, color: colors.textPrimary),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.glassOverlay,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.add, size: 20, color: colors.textPrimary),
            ),
            onPressed: _pickCustomRingtone,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors.glassBgStart, colors.glassBgEnd],
              ),
            ),
          ),
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withAlpha(15),
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.orbSecondary,
              ),
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                // Browse system ringtones card
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors.accent.withAlpha(25),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: colors.accent.withAlpha(50),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.divider.withAlpha(20),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          leading:
                              _loadingSystem
                                  ? SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colors.accent,
                                    ),
                                  )
                                  : Icon(
                                    Icons.library_music_outlined,
                                    color: colors.accent,
                                    size: 28,
                                  ),
                          title: Text(
                            _loadingSystem
                                ? 'Loading...'
                                : 'Browse system ringtones',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                              fontSize: 16,
                            ),
                          ),
                          subtitle: Text(
                            'Pick from your device\'s ringtone list',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right,
                            size: 24,
                            color: colors.accent,
                          ),
                          onTap: _loadingSystem ? null : _loadSystemRingtones,
                        ),
                      ),
                    ),
                  ),
                ),

                // System Ringtones Section
                if (defaultRingtones.isNotEmpty) ...[
                  _buildSectionHeader(
                    'System Ringtones',
                    defaultRingtones.length,
                    colors,
                  ),
                  const SizedBox(height: 12),
                  ...defaultRingtones.map(
                    (r) => _buildRingtoneTile(r, colors, isDefault: true),
                  ),
                  const SizedBox(height: 24),
                ],

                // Custom Ringtones Section
                if (customRingtones.isNotEmpty) ...[
                  _buildSectionHeader(
                    'Custom Ringtones',
                    customRingtones.length,
                    colors,
                  ),
                  const SizedBox(height: 12),
                  ...customRingtones.map(
                    (r) => _buildRingtoneTile(r, colors, isDefault: false),
                  ),
                ],

                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    String title,
    int count,
    AppSemanticColors colors,
  ) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: colors.textSecondary,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: colors.inputFill,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRingtoneTile(
    Map<String, String> ringtone,
    AppSemanticColors colors, {
    required bool isDefault,
  }) {
    final name = ringtone['name'] ?? '';
    final uri = ringtone['uri'];
    final isSelected = name == _selectedRingtone;
    final isPlaying = _playingUri == uri && uri != null && uri.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => _selectRingtone(name, uri, isDefault),
        child: Container(
          decoration: BoxDecoration(
            color: isSelected ? colors.accent.withAlpha(30) : colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? colors.accent.withAlpha(120) : colors.divider,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.divider.withAlpha(isSelected ? 30 : 8),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // Play / Selection indicator
                GestureDetector(
                  onTap: () => isDefault ? null : _playPreview(uri),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color:
                          isSelected
                              ? colors.accent.withAlpha(40)
                              : colors.accentDim,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            isSelected
                                ? colors.accent.withAlpha(80)
                                : colors.divider,
                      ),
                    ),
                    child: Center(
                      child:
                          isPlaying
                              ? _buildPlayingIndicator(colors.accent)
                              : Icon(
                                isDefault ? Icons.music_note : Icons.play_arrow,
                                color:
                                    isSelected
                                        ? colors.accent
                                        : colors.textHint,
                                size: 22,
                              ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                // Name and subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                          color: colors.textPrimary,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isDefault ? 'Built-in' : 'Custom',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                // Selection check
                if (isSelected)
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: colors.accent.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check, color: colors.accent, size: 18),
                  )
                else
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.divider, width: 2),
                    ),
                  ),
                const SizedBox(width: 8),
                // Delete button for custom
                if (!isDefault)
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      color: colors.destructive,
                      size: 20,
                    ),
                    onPressed: () => _deleteRingtone(name),
                    tooltip: 'Delete custom ringtone',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayingIndicator(Color color) {
    return SizedBox(
      width: 22,
      height: 22,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _bar(6, color),
            const SizedBox(width: 2),
            _bar(12, color),
            const SizedBox(width: 2),
            _bar(8, color),
          ],
        ),
      ),
    );
  }

  Widget _bar(double height, Color color) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 3,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
