import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/theme_colors.dart';
import 'icon_editor_screen.dart';

class IconPickerScreen extends StatefulWidget {
  const IconPickerScreen({super.key});

  @override
  State<IconPickerScreen> createState() => _IconPickerScreenState();
}

class _IconPickerScreenState extends State<IconPickerScreen> {
  static const _channel = MethodChannel('com.colibry.phone/icon');
  static const _kSelectedIcon = 'app_icon_selected';
  static const _kCustomIcons = 'app_icon_custom_list';
  static const _kCustomConfigsMap = 'app_icon_custom_configs_map';

  String _selectedIcon = 'classic';
  List<String> _customIcons = [];
  Map<String, Map<String, dynamic>> _customConfigs = {};
  bool _applying = false;

  static const _builtInIcons = [
    _IconOption('default', 'Default', 'assets/icon_default.png'),
    _IconOption('aurora', 'Aurora', 'assets/icon_aurora.png'),
    _IconOption('htc', 'HTC', 'assets/icon_htc.png'),
    _IconOption('material', 'Material', 'assets/icon_material.png'),
    _IconOption('minimal', 'Minimal', 'assets/icon_minimal.png'),
    _IconOption('modern', 'Modern', 'assets/icon_modern.png'),
    _IconOption('oxygen', 'Oxygen', 'assets/icon_oxygen.png'),
    _IconOption('pro', 'Pro', 'assets/icon_pro.png'),
  ];

  static const _aliasMap = {
    'default': 'MainActivityDefault',
    'aurora': 'MainActivityAurora',
    'htc': 'MainActivityHtc',
    'material': 'MainActivityMaterial',
    'modern': 'MainActivityModern',
    'minimal': 'MainActivityMinimal',
    'pro': 'MainActivityPro',
    'oxygen': 'MainActivityOxygen',
  };

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final customList = prefs.getStringList(_kCustomIcons) ?? [];
    final configsJson = prefs.getString(_kCustomConfigsMap) ?? '{}';

    Map<String, Map<String, dynamic>> configs = {};
    try {
      final decoded = json.decode(configsJson) as Map<String, dynamic>;
      configs = decoded.map(
        (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
      );
    } catch (_) {}

    String selected = prefs.getString(_kSelectedIcon) ?? 'default';

    setState(() {
      _selectedIcon = selected;
      _customIcons = customList;
      _customConfigs = configs;
    });
  }

  Future<void> _applyPresetIcon(String iconId) async {
    if (_applying) return;
    setState(() => _applying = true);

    try {
      final alias = _aliasMap[iconId] ?? 'MainActivityClassic';
      await _channel.invokeMethod('setAppIcon', {'alias': alias});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSelectedIcon, iconId);
      setState(() => _selectedIcon = iconId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'App icon changed. It may take a few seconds to update on your home screen.',
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to change icon: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<void> _applyCustomIcon(String filePath, int index) async {
    if (_applying) return;
    setState(() => _applying = true);

    try {
      // 1. Enable MainActivityCustom native alias
      await _channel.invokeMethod('setAppIcon', {
        'alias': 'MainActivityCustom',
      });

      // 2. Request pinning a home screen shortcut with the customized icon bitmap
      final bool success = await _channel.invokeMethod('pinAppShortcut', {
        'imagePath': filePath,
        'label': 'Phone',
      });

      final prefs = await SharedPreferences.getInstance();
      final iconId = 'custom_$index';
      await prefs.setString(_kSelectedIcon, iconId);
      setState(() => _selectedIcon = iconId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'App icon set to Custom. Please confirm home screen shortcut pinning.'
                  : 'Custom icon applied successfully.',
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to apply custom icon: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<void> _openIconEditor({
    Map<String, dynamic>? initialConfig,
    String? editPath,
  }) async {
    if (_customIcons.length >= 20 && editPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maximum 20 custom icons allowed. Delete one first.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder:
            (context) => IconEditorScreen(
              initialConfig: initialConfig,
              editPath: editPath,
            ),
      ),
    );

    if (result != null) {
      final filePath = result['filePath'] as String;
      final config = result['config'] as Map<String, dynamic>;

      setState(() {
        if (editPath == null) {
          _customIcons.add(filePath);
        }
        _customConfigs[filePath] = config;
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kCustomIcons, _customIcons);
      await prefs.setString(_kCustomConfigsMap, json.encode(_customConfigs));
    }
  }

  Future<void> _deleteCustomIcon(int index) async {
    final path = _customIcons[index];
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}

    setState(() {
      _customIcons.removeAt(index);
      _customConfigs.remove(path);
      // Reset selection if the deleted icon was active
      if (_selectedIcon == 'custom_$index') {
        _selectedIcon = 'classic';
      }
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kCustomIcons, _customIcons);
    await prefs.setString(_kCustomConfigsMap, json.encode(_customConfigs));
    await prefs.setString(_kSelectedIcon, _selectedIcon);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.scaffold,
      appBar: AppBar(
        title: const Text('App Icon'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Built-in Presets',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Choose from system default styled icons matching your launcher style.',
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
            const SizedBox(height: 16),
            _buildBuiltInGrid(colors),
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  'Custom Icons',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_customIcons.length}/20',
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_customIcons.isNotEmpty) ...[
              _buildCustomGrid(colors),
              const SizedBox(height: 20),
            ],
            _buildCreateButton(colors),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildBuiltInGrid(AppSemanticColors colors) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.82,
      ),
      itemCount: _builtInIcons.length,
      itemBuilder: (context, index) {
        final icon = _builtInIcons[index];
        final isSelected = _selectedIcon == icon.id;
        return _IconTile(
          assetPath: icon.assetPath,
          label: icon.label,
          isSelected: isSelected,
          onTap: () => _applyPresetIcon(icon.id),
          colors: colors,
        );
      },
    );
  }

  Widget _buildCustomGrid(AppSemanticColors colors) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: _customIcons.length,
      itemBuilder: (context, index) {
        final path = _customIcons[index];
        final isSelected = _selectedIcon == 'custom_$index';
        final config = _customConfigs[path];
        return _CustomIconTile(
          path: path,
          isSelected: isSelected,
          onTap: () => _applyCustomIcon(path, index),
          onDelete: () => _deleteCustomIcon(index),
          onEdit: () => _openIconEditor(initialConfig: config, editPath: path),
          colors: colors,
        );
      },
    );
  }

  Widget _buildCreateButton(AppSemanticColors colors) {
    return InkWell(
      onTap: () => _openIconEditor(),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: colors.accent.withAlpha(20),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.accent.withAlpha(80), width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.palette_rounded, size: 24, color: colors.accent),
            const SizedBox(width: 8),
            Text(
              'Create Custom Icon',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colors.accent,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconOption {
  final String id;
  final String label;
  final String assetPath;

  const _IconOption(this.id, this.label, this.assetPath);
}

class _IconTile extends StatelessWidget {
  final String assetPath;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final AppSemanticColors colors;

  const _IconTile({
    required this.assetPath,
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent.withAlpha(15) : colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colors.accent : colors.divider,
            width: isSelected ? 2 : 1,
          ),
          boxShadow:
              isSelected
                  ? [
                    BoxShadow(
                      color: colors.accent.withAlpha(10),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ]
                  : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
                errorBuilder:
                    (context, error, stackTrace) => Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [colors.accent, colors.accent.withAlpha(180)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.image_outlined,
                          color: Colors.white54,
                          size: 24,
                        ),
                      ),
                    ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: colors.textPrimary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            if (isSelected)
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                ),
              )
            else
              const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _CustomIconTile extends StatelessWidget {
  final String path;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onEdit;
  final AppSemanticColors colors;

  const _CustomIconTile({
    required this.path,
    required this.isSelected,
    required this.onTap,
    required this.onDelete,
    required this.onEdit,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent.withAlpha(20) : colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colors.accent : colors.divider,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(30),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                      image: DecorationImage(
                        image: FileImage(File(path)),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Custom',
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.textPrimary,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (isSelected)
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                      ),
                    )
                  else
                    const SizedBox(height: 5),
                ],
              ),
            ),
            // Edit Button (Top-Left)
            Positioned(
              top: 6,
              left: 6,
              child: GestureDetector(
                onTap: onEdit,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(40),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.edit_rounded,
                    size: 12,
                    color: colors.accent,
                  ),
                ),
              ),
            ),
            // Delete Button (Top-Right)
            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: onDelete,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(40),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 12,
                    color: Colors.red.shade600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
