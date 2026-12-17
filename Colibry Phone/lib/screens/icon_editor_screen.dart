import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../services/theme_colors.dart';

class IconEditorScreen extends StatefulWidget {
  final Map<String, dynamic>? initialConfig;
  final String? editPath;

  const IconEditorScreen({super.key, this.initialConfig, this.editPath});

  @override
  State<IconEditorScreen> createState() => _IconEditorScreenState();
}

class _IconEditorScreenState extends State<IconEditorScreen> {
  final GlobalKey _previewKey = GlobalKey();

  // Background
  bool _isGradient = true;
  bool _transparentBg = false;
  Color _bgColor1 = const Color(0xFF0381FE);
  Color _bgColor2 = const Color(0xFF0053D6);

  // Overlay
  String _overlayType = 'icon'; // 'icon' or 'image'
  IconData _selectedIcon = Icons.phone_android_rounded;
  String? _imagePath;
  double _overlayScale = 1.0;
  double _overlayRotation = 0.0; // in radians
  bool _forceFillIcon = false;

  // Glow
  Color _glowColor = const Color(0xFF0381FE);
  double _glowRadius = 15.0;
  double _glowOpacity = 0.4;

  // Border
  Color _borderColor = const Color(0xFFFFFFFF);
  double _borderWidth = 0.0;

  // Shape
  String _shape = 'squircle'; // 'circle', 'rounded', 'squircle'

  final List<Color> _presetColors = [
    const Color(0xFF0381FE), // Blue
    const Color(0xFF6366F1), // Indigo
    const Color(0xFF34C759), // Green
    const Color(0xFFFF9500), // Orange
    const Color(0xFF8B5CF6), // Purple
    const Color(0xFFEC4899), // Pink
    const Color(0xFFEF4444), // Red
    const Color(0xFF06B6D4), // Cyan
    const Color(0xFFFBBF24), // Yellow
    const Color(0xFF14B8A6), // Teal
    const Color(0xFF0F172A), // Slate Dark
    const Color(0xFFFFFFFF), // White
    const Color(0xFF000000), // Black
  ];

  final List<IconData> _selectableIcons = [
    Icons.phone_android_rounded,
    Icons.phone_iphone_rounded,
    Icons.phone_rounded,
    Icons.dialpad_rounded,
    Icons.people_rounded,
    Icons.star_rounded,
    Icons.bolt_rounded,
    Icons.diamond_rounded,
    Icons.favorite_rounded,
    Icons.home_rounded,
    Icons.chat_bubble_rounded,
    Icons.camera_alt_rounded,
    Icons.settings_rounded,
    Icons.music_note_rounded,
    Icons.gamepad_rounded,
    Icons.auto_awesome_rounded,
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialConfig != null) {
      final config = widget.initialConfig!;
      _transparentBg =
          config['backgroundType'] == 'transparent' ||
          (config['transparentBg'] as bool? ?? false);
      _isGradient = config['backgroundType'] == 'gradient';
      _bgColor1 = Color(config['backgroundColor1'] as int);
      _bgColor2 = Color(config['backgroundColor2'] as int);
      _overlayType = config['overlayType'] as String;
      _forceFillIcon = config['forceFillIcon'] as bool? ?? false;
      if (_overlayType == 'icon') {
        final code = config['overlayIconCode'] as int;
        _selectedIcon = _selectableIcons.firstWhere(
          (icon) => icon.codePoint == code,
          orElse: () => Icons.phone_android_rounded,
        );
      } else {
        _imagePath = config['overlayImagePath'] as String?;
      }
      _overlayScale = (config['overlayScale'] as num).toDouble();
      _overlayRotation = (config['overlayRotation'] as num).toDouble();
      _glowColor = Color(config['glowColor'] as int);
      _glowRadius = (config['glowRadius'] as num).toDouble();
      _glowOpacity = (config['glowOpacity'] as num? ?? 0.4).toDouble();
      _borderColor = Color(config['borderColor'] as int);
      _borderWidth = (config['borderWidth'] as num).toDouble();
      _shape = config['shape'] as String? ?? 'squircle';
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 90,
    );
    if (image != null) {
      setState(() {
        _imagePath = image.path;
        _overlayType = 'image';
      });
    }
  }

  Future<void> _saveIcon() async {
    try {
      // Capture PNG bytes using RepaintBoundary
      final boundary =
          _previewKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      // High pixel ratio yields clean 512x512 PNG representation
      final image = await boundary.toImage(pixelRatio: 4.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final dir = await getApplicationDocumentsDirectory();
      final iconDir = Directory('${dir.path}/custom_icons');
      if (!await iconDir.exists()) await iconDir.create(recursive: true);

      String filePath;
      if (widget.editPath != null) {
        filePath = widget.editPath!;
        final file = File(filePath);
        if (await file.exists()) await file.delete();
      } else {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        filePath = '${iconDir.path}/custom_icon_$timestamp.png';
      }

      final file = File(filePath);
      await file.writeAsBytes(pngBytes);

      // Prepare configuration JSON
      final config = {
        'backgroundType':
            _transparentBg
                ? 'transparent'
                : (_isGradient ? 'gradient' : 'solid'),
        'backgroundColor1': _bgColor1.toARGB32(),
        'backgroundColor2': _bgColor2.toARGB32(),
        'overlayType': _overlayType,
        'overlayIconCode': _selectedIcon.codePoint,
        'overlayIconFontFamily': _selectedIcon.fontFamily,
        'overlayImagePath': _imagePath,
        'overlayScale': _overlayScale,
        'overlayRotation': _overlayRotation,
        'forceFillIcon': _forceFillIcon,
        'glowColor': _glowColor.toARGB32(),
        'glowRadius': _glowRadius,
        'glowOpacity': _glowOpacity,
        'borderColor': _borderColor.toARGB32(),
        'borderWidth': _borderWidth,
        'shape': _shape,
        'transparentBg': _transparentBg,
      };

      if (mounted) {
        Navigator.pop(context, {'filePath': filePath, 'config': config});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save customized icon: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.scaffold,
      appBar: AppBar(
        title: Text(widget.editPath != null ? 'Edit Icon' : 'Customize Icon'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.check), onPressed: _saveIcon),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Live Preview Card
            Expanded(
              flex: 4,
              child: Container(
                color: colors.scaffold,
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RepaintBoundary(
                          key: _previewKey,
                          child: Container(
                            width: 140,
                            height: 140,
                            color: Colors.transparent,
                            child: Center(child: _buildIconPreview(120)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Live Preview',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Control panel
            Expanded(
              flex: 6,
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(20),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: DefaultTabController(
                  length: 5,
                  child: Column(
                    children: [
                      TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        indicatorColor: colors.accent,
                        labelColor: colors.accent,
                        unselectedLabelColor: colors.textSecondary,
                        tabs: const [
                          Tab(text: 'Shape'),
                          Tab(text: 'Background'),
                          Tab(text: 'Artwork'),
                          Tab(text: 'Glow'),
                          Tab(text: 'Border'),
                        ],
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildShapeTab(colors),
                            _buildBgTab(colors),
                            _buildArtworkTab(colors),
                            _buildGlowTab(colors),
                            _buildBorderTab(colors),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconPreview(double size) {
    final double radius =
        _shape == 'circle'
            ? size / 2
            : _shape == 'rounded'
            ? size * 0.22
            : 0.0;

    Widget iconContent;
    if (_overlayType == 'icon') {
      iconContent = Icon(
        _selectedIcon,
        color: Colors.white,
        size: size * 0.5 * _overlayScale,
      );
    } else if (_imagePath != null) {
      iconContent = ClipRRect(
        borderRadius:
            _shape == 'circle'
                ? BorderRadius.circular(size / 2)
                : _shape == 'rounded'
                ? BorderRadius.circular(radius)
                : BorderRadius.zero,
        child: Image.file(
          File(_imagePath!),
          fit: _forceFillIcon ? BoxFit.fill : BoxFit.cover,
          width: size * _overlayScale,
          height: size * _overlayScale,
        ),
      );
    } else {
      iconContent = Icon(
        Icons.phone_rounded,
        color: Colors.white,
        size: size * 0.5 * _overlayScale,
      );
    }

    if (_overlayRotation != 0.0) {
      iconContent = Transform.rotate(
        angle: _overlayRotation,
        child: iconContent,
      );
    }

    if (_transparentBg) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: iconContent),
      );
    }

    final boxDecoration = BoxDecoration(
      shape: _shape == 'circle' ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: _shape == 'rounded' ? BorderRadius.circular(radius) : null,
      gradient:
          _isGradient
              ? LinearGradient(
                colors: [_bgColor1, _bgColor2],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
              : null,
      color: _isGradient ? null : _bgColor1,
    );

    Widget decoratedBox;

    if (_shape == 'squircle') {
      decoratedBox = ClipPath(
        clipper: SquircleClipper(),
        child: Container(
          width: size,
          height: size,
          decoration: boxDecoration,
          child: Center(child: iconContent),
        ),
      );
    } else {
      decoratedBox = Container(
        width: size,
        height: size,
        decoration: boxDecoration,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Center(child: iconContent),
        ),
      );
    }

    // Border layer
    if (_borderWidth > 0) {
      Widget borderLayer;
      if (_shape == 'circle') {
        borderLayer = Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _borderColor, width: _borderWidth),
          ),
        );
      } else if (_shape == 'rounded') {
        borderLayer = Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: _borderColor, width: _borderWidth),
          ),
        );
      } else {
        // Squircle border
        borderLayer = CustomPaint(
          size: Size(size, size),
          painter: SquircleBorderPainter(
            color: _borderColor,
            strokeWidth: _borderWidth,
          ),
        );
      }

      decoratedBox = Stack(children: [decoratedBox, borderLayer]);
    }

    // Glow wrapper
    if (_glowRadius > 0) {
      return Container(
        decoration: BoxDecoration(
          shape: _shape == 'circle' ? BoxShape.circle : BoxShape.rectangle,
          borderRadius:
              _shape == 'rounded' ? BorderRadius.circular(radius) : null,
          boxShadow: [
            BoxShadow(
              color: _glowColor.withValues(alpha: _glowOpacity),
              blurRadius: _glowRadius,
              spreadRadius: 1,
            ),
          ],
        ),
        child: decoratedBox,
      );
    }

    return decoratedBox;
  }

  // --- EDITOR TABS ---

  Widget _buildShapeTab(AppSemanticColors colors) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Icon Outer Shape',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildShapeCard(
              'squircle',
              'Squircle',
              Icons.crop_portrait_rounded,
              colors,
            ),
            _buildShapeCard('circle', 'Circle', Icons.circle, colors),
            _buildShapeCard(
              'rounded',
              'Rounded Rect',
              Icons.crop_square_rounded,
              colors,
            ),
          ],
        ),
        const SizedBox(height: 24),
        Card(
          color: colors.surface,
          child: SwitchListTile(
            title: const Text('Transparent Background'),
            subtitle: const Text('Remove background color for PNG icon'),
            value: _transparentBg,
            onChanged: (v) => setState(() => _transparentBg = v),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: colors.surface,
          child: SwitchListTile(
            title: const Text('Force Fill Image'),
            subtitle: const Text('Stretch image to fill entire icon space'),
            value: _forceFillIcon,
            onChanged:
                _overlayType == 'image'
                    ? (v) => setState(() => _forceFillIcon = v)
                    : null,
          ),
        ),
        if (!_transparentBg) ...[
          const SizedBox(height: 24),
          Text(
            'Background Colors',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                'Background Mode',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
              const Spacer(),
              ChoiceChip(
                label: const Text('Gradient'),
                selected: _isGradient,
                onSelected: (v) => setState(() => _isGradient = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Solid'),
                selected: !_isGradient,
                onSelected: (v) => setState(() => _isGradient = false),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Primary Color',
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          _buildColorPickerGrid(
            (c) => setState(() => _bgColor1 = c),
            _bgColor1,
          ),
        ],
      ],
    );
  }

  Widget _buildShapeCard(
    String value,
    String label,
    IconData icon,
    AppSemanticColors colors,
  ) {
    final isSelected = _shape == value;
    return GestureDetector(
      onTap: () => setState(() => _shape = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 90,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent.withAlpha(20) : colors.surface,
          border: Border.all(
            color: isSelected ? colors.accent : colors.divider,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 36,
              color: isSelected ? colors.accent : colors.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? colors.accent : colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBgTab(AppSemanticColors colors) {
    if (_transparentBg) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: colors.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(
                    Icons.layers_clear_rounded,
                    size: 48,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Transparent Background Enabled',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'The icon will be saved as a PNG with transparent background. Go to Shape tab to disable this.',
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text(
              'Background Mode',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const Spacer(),
            ChoiceChip(
              label: const Text('Gradient'),
              selected: _isGradient,
              onSelected: (v) => setState(() => _isGradient = true),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Solid'),
              selected: !_isGradient,
              onSelected: (v) => setState(() => _isGradient = false),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'Primary Color',
          style: TextStyle(fontSize: 13, color: colors.textSecondary),
        ),
        const SizedBox(height: 8),
        _buildColorPickerGrid((c) => setState(() => _bgColor1 = c), _bgColor1),
        if (_isGradient) ...[
          const SizedBox(height: 20),
          Text(
            'Gradient Secondary Color',
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          _buildColorPickerGrid(
            (c) => setState(() => _bgColor2 = c),
            _bgColor2,
          ),
        ],
      ],
    );
  }

  Widget _buildArtworkTab(AppSemanticColors colors) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text(
              'Artwork Type',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const Spacer(),
            ChoiceChip(
              label: const Text('Icon'),
              selected: _overlayType == 'icon',
              onSelected: (v) => setState(() => _overlayType = 'icon'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Gallery Photo'),
              selected: _overlayType == 'image',
              onSelected: (v) {
                if (_imagePath == null) {
                  _pickImage();
                } else {
                  setState(() => _overlayType = 'image');
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_overlayType == 'icon') ...[
          Text(
            'Choose Icon Art',
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 6,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: _selectableIcons.length,
            itemBuilder: (context, index) {
              final icon = _selectableIcons[index];
              final isSelected = _selectedIcon == icon;
              return GestureDetector(
                onTap: () => setState(() => _selectedIcon = icon),
                child: Container(
                  decoration: BoxDecoration(
                    color:
                        isSelected
                            ? colors.accent.withAlpha(40)
                            : colors.surface,
                    border: Border.all(
                      color: isSelected ? colors.accent : colors.divider,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      color: isSelected ? colors.accent : colors.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: colors.divider),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                if (_imagePath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(_imagePath!),
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  Icon(Icons.photo, size: 44, color: colors.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _imagePath != null
                            ? 'Custom Image Selected'
                            : 'No Image Chosen',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        _imagePath != null
                            ? 'Stored locally in app documents'
                            : 'Upload custom graphic',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(onPressed: _pickImage, child: const Text('Change')),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Text(
              'Artwork Scale',
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const Spacer(),
            Text(
              '${(_overlayScale * 100).toInt()}%',
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
          ],
        ),
        Slider(
          value: _overlayScale,
          min: 0.5,
          max: 1.8,
          onChanged: (v) => setState(() => _overlayScale = v),
        ),
        Row(
          children: [
            Text(
              'Artwork Rotation',
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const Spacer(),
            Text(
              '${(_overlayRotation * 180 / 3.14159).toInt()}°',
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
          ],
        ),
        Slider(
          value: _overlayRotation,
          min: -3.14159,
          max: 3.14159,
          onChanged: (v) => setState(() => _overlayRotation = v),
        ),
      ],
    );
  }

  Widget _buildGlowTab(AppSemanticColors colors) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Glow Color',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        _buildColorPickerGrid(
          (c) => setState(() => _glowColor = c),
          _glowColor,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text(
              'Glow Radius',
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const Spacer(),
            Text(
              '${_glowRadius.toInt()}px',
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
          ],
        ),
        Slider(
          value: _glowRadius,
          min: 0,
          max: 30,
          onChanged: (v) => setState(() => _glowRadius = v),
        ),
        Row(
          children: [
            Text(
              'Glow Intensity',
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const Spacer(),
            Text(
              '${(_glowOpacity * 100).toInt()}%',
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
          ],
        ),
        Slider(
          value: _glowOpacity,
          min: 0,
          max: 0.8,
          onChanged: (v) => setState(() => _glowOpacity = v),
        ),
      ],
    );
  }

  Widget _buildBorderTab(AppSemanticColors colors) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Border Color',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        _buildColorPickerGrid(
          (c) => setState(() => _borderColor = c),
          _borderColor,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Text(
              'Border Width',
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const Spacer(),
            Text(
              '${_borderWidth.toStringAsFixed(1)}px',
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
          ],
        ),
        Slider(
          value: _borderWidth,
          min: 0.0,
          max: 6.0,
          onChanged: (v) => setState(() => _borderWidth = v),
        ),
      ],
    );
  }

  Widget _buildColorPickerGrid(
    Function(Color) onSelected,
    Color currentSelected,
  ) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: _presetColors.length,
      itemBuilder: (context, index) {
        final color = _presetColors[index];
        final isSelected = currentSelected.toARGB32() == color.toARGB32();
        return GestureDetector(
          onTap: () => onSelected(color),
          child: Container(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.white : Colors.black.withAlpha(30),
                width: isSelected ? 3 : 1.5,
              ),
              boxShadow:
                  isSelected
                      ? [
                        BoxShadow(
                          color: Colors.black.withAlpha(40),
                          blurRadius: 4,
                          spreadRadius: 1,
                        ),
                      ]
                      : null,
            ),
          ),
        );
      },
    );
  }
}

class SquircleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;
    path.moveTo(0, h / 2);
    path.cubicTo(0, h * 0.05, w * 0.05, 0, w / 2, 0);
    path.cubicTo(w * 0.95, 0, w, h * 0.05, w, h / 2);
    path.cubicTo(w, h * 0.95, w * 0.95, h, w / 2, h);
    path.cubicTo(w * 0.05, h, 0, h * 0.95, 0, h / 2);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class SquircleBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  SquircleBorderPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true;

    final path = Path();
    final w = size.width;
    final h = size.height;
    path.moveTo(0, h / 2);
    path.cubicTo(0, h * 0.05, w * 0.05, 0, w / 2, 0);
    path.cubicTo(w * 0.95, 0, w, h * 0.05, w, h / 2);
    path.cubicTo(w, h * 0.95, w * 0.95, h, w / 2, h);
    path.cubicTo(w * 0.05, h, 0, h * 0.95, 0, h / 2);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant SquircleBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
