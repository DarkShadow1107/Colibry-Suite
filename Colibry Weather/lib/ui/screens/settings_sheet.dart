import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';
import '../../models/location_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/weather_api_service.dart';
import '../../services/settings_service.dart';
import '../theme/colors.dart';
import '../widgets/glass_container.dart';
import '../widgets/weather_animations.dart';
import 'contact_screen.dart';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key});

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  final _searchController = TextEditingController();
  final _apiService = OpenMeteoApiService();
  List<LocationData> _searchResults = [];
  bool _isSearching = false;
  String? _searchError;
  bool _showLocationSearch = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  GlassTheme get gt =>
      context.read<ThemeSettings>().isDark ? GlassTheme.dark : GlassTheme.light;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.colors;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.backgroundCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0x40FFFFFF),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'SETTINGS',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: theme.secondary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _sectionLabel(context, 'LOCATIONS'),
              const SizedBox(height: 4),
              ...provider.savedLocations.asMap().entries.map((entry) {
                final index = entry.key;
                final loc = entry.value;
                final isSelected = index == provider.selectedLocationIndex;
                return _locationRow(
                    context, loc, index, isSelected, provider, theme);
              }),
              const SizedBox(height: 4),
              _searchToggleRow(context, provider, theme),
              if (_showLocationSearch) _buildSearchSection(provider, theme),
              const SizedBox(height: 16),
              _sectionLabel(context, 'UNITS'),
              const SizedBox(height: 4),
              _unitRow(
                context,
                LucideIcons.thermometer,
                'Temperature',
                provider.temperatureUnit,
                ['°C', '°F'],
                ['celsius', 'fahrenheit'],
                (v) => provider.setTemperatureUnit(v),
                theme,
              ),
              _unitRow(
                context,
                LucideIcons.wind,
                'Wind Speed',
                provider.windSpeedUnit,
                ['km/h', 'mph'],
                ['kmh', 'mph'],
                (v) => provider.setWindSpeedUnit(v),
                theme,
              ),
              _unitRow(
                context,
                LucideIcons.gauge,
                'Pressure',
                provider.pressureUnit,
                ['hPa', 'inHg'],
                ['hpa', 'inhg'],
                (v) => provider.setPressureUnit(v),
                theme,
              ),
              const SizedBox(height: 16),
              _sectionLabel(context, 'DATA UPDATES'),
              const SizedBox(height: 4),
              _refreshIntervalRow(context, provider, theme),
              const SizedBox(height: 16),
              _sectionLabel(context, 'APPEARANCE'),
              const SizedBox(height: 4),
              _reduceMotionRow(context, theme),
              const SizedBox(height: 4),
              _brightnessRow(context, theme),
              const SizedBox(height: 4),
              _weatherShowcaseRow(context, theme),
              const SizedBox(height: 16),
              _sectionLabel(context, 'EXPERIMENTAL'),
              const SizedBox(height: 4),
              _threeDRow(context, theme),
              const SizedBox(height: 4),
              _wiperRow(context, theme),
              const SizedBox(height: 16),
              _sectionLabel(context, 'THEME'),
              const SizedBox(height: 4),
              _buildThemeGrid(context, theme),
              const SizedBox(height: 16),
              _sectionLabel(context, 'LEGAL'),
              const SizedBox(height: 4),
              _legalRow(context, LucideIcons.shield, 'Privacy Policy', theme),
              const SizedBox(height: 4),
              _legalRow(context, LucideIcons.fileText, 'Terms of Use', theme),
              const SizedBox(height: 4),
              _legalRow(context, LucideIcons.mail, 'Contact', theme),
              const SizedBox(height: 4),
              _legalRow(
                  context, LucideIcons.messageCircle, 'Help & Feedback', theme),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  'Weather  ·  v0.95 Beta',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: gt.textMuted.withValues(alpha: 0.5),
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 28),
            ],
          ),
        );
      },
    );
  }

  Widget _legalRow(BuildContext context, IconData icon, String title,
      ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
      child: GestureDetector(
        onTap: () {
          Widget screen;
          switch (title) {
            case 'Privacy Policy':
              screen = const ZenithLegalDocumentScreen(
                profile: ZenithSupportProfiles.weather,
                document: ZenithLegalDocument.privacy,
              );
              break;
            case 'Terms of Use':
              screen = const ZenithLegalDocumentScreen(
                profile: ZenithSupportProfiles.weather,
                document: ZenithLegalDocument.terms,
              );
              break;
            case 'Contact':
              screen = const ContactScreen();
              break;
            case 'Help & Feedback':
              Navigator.pop(context);
              ZenithSupportSheet.show(
                context,
                profile: ZenithSupportProfiles.weather,
              );
              return;
            default:
              return;
          }
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => screen),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: gt.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gt.glassBorder, width: 1.0),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: gt.textSecondary),
              const SizedBox(width: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: gt.textPrimary,
                ),
              ),
              const Spacer(),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: gt.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchToggleRow(
    BuildContext context,
    WeatherProvider provider,
    ZenithThemeColors theme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
      child: GestureDetector(
        onTap: () => setState(() => _showLocationSearch = !_showLocationSearch),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: gt.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _showLocationSearch
                  ? theme.primary.withAlpha(80)
                  : gt.glassBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.plus,
                size: 18,
                color: _showLocationSearch ? theme.primary : gt.textSecondary,
              ),
              const SizedBox(width: 12),
              Text(
                'Add Location',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: _showLocationSearch ? theme.primary : gt.textPrimary,
                ),
              ),
              const Spacer(),
              Icon(
                _showLocationSearch
                    ? LucideIcons.chevronUp
                    : LucideIcons.chevronDown,
                size: 16,
                color: gt.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchSection(
      WeatherProvider provider, ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: gt.glassWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: gt.glassBorder),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.search, size: 16, color: gt.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(color: gt.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search city...',
                      hintStyle: TextStyle(color: gt.textMuted, fontSize: 14),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onChanged: _onSearchChanged,
                    onSubmitted: (_) =>
                        _onSearchChanged(_searchController.text),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchController.clear();
                      setState(() => _searchResults = []);
                    },
                    child: Icon(LucideIcons.x, size: 16, color: gt.textMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (_isSearching)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          if (_searchError != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(_searchError!,
                  style:
                      const TextStyle(fontSize: 12, color: Colors.redAccent)),
            ),
          ..._searchResults
              .map((loc) => _searchResultRow(context, loc, provider, theme)),
        ],
      ),
    );
  }

  Future<void> _onSearchChanged(String query) async {
    if (query.trim().length < 2) {
      setState(() {
        _searchResults = [];
        _searchError = null;
      });
      return;
    }
    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    try {
      final results = await _apiService.searchCities(query.trim());
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _searchError = e.toString();
          _isSearching = false;
        });
      }
    }
  }

  Widget _searchResultRow(
    BuildContext context,
    LocationData loc,
    WeatherProvider provider,
    ZenithThemeColors theme,
  ) {
    final exists = provider.savedLocations.any(
      (l) =>
          (l.latitude - loc.latitude).abs() < 0.001 &&
          (l.longitude - loc.longitude).abs() < 0.001,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: GestureDetector(
        onTap: exists
            ? null
            : () {
                provider.addLocation(loc);
                setState(() {
                  _searchResults = [];
                  _searchController.clear();
                  _showLocationSearch = false;
                });
                Navigator.pop(context);
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: gt.glassWhite,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.mapPin, size: 16, color: gt.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(loc.name,
                        style: TextStyle(
                            color: gt.textPrimary,
                            fontWeight: FontWeight.w500,
                            fontSize: 13)),
                    if (loc.country != null)
                      Text(loc.country!,
                          style: TextStyle(color: gt.textMuted, fontSize: 11)),
                  ],
                ),
              ),
              if (exists)
                Icon(LucideIcons.check, size: 16, color: theme.secondary)
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: theme.primary.withAlpha(40),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('Add',
                      style: TextStyle(
                          color: theme.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    final theme = context.watch<ThemeSettings>().colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: theme.secondary,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }

  Widget _refreshIntervalRow(
    BuildContext context,
    WeatherProvider provider,
    ZenithThemeColors theme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _chooseRefreshInterval(context, provider, theme),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: gt.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gt.glassBorder),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.refreshCw, size: 18, color: theme.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Automatic refresh',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: gt.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Only the selected city is refreshed',
                      style: TextStyle(fontSize: 11, color: gt.textMuted),
                    ),
                  ],
                ),
              ),
              Text(
                RefreshIntervalSettings.labelFor(
                    provider.refreshIntervalMinutes),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: theme.primary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(LucideIcons.chevronRight, size: 16, color: gt.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseRefreshInterval(
    BuildContext context,
    WeatherProvider provider,
    ZenithThemeColors theme,
  ) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: theme.backgroundCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
              child: Text(
                'Refresh frequency',
                style: TextStyle(
                  color: gt.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ...RefreshIntervalSettings.presetMinutes.map(
              (minutes) => ListTile(
                leading: Icon(
                  provider.refreshIntervalMinutes == minutes
                      ? LucideIcons.checkCircle
                      : LucideIcons.circle,
                  color: provider.refreshIntervalMinutes == minutes
                      ? theme.primary
                      : gt.textMuted,
                  size: 20,
                ),
                title: Text(
                  RefreshIntervalSettings.labelFor(minutes),
                  style: TextStyle(color: gt.textPrimary, fontSize: 14),
                ),
                onTap: () => Navigator.pop(sheetContext, minutes),
              ),
            ),
            ListTile(
              leading: const Icon(LucideIcons.slidersHorizontal, size: 20),
              title: Text(
                'Custom interval',
                style: TextStyle(color: gt.textPrimary, fontSize: 14),
              ),
              subtitle: Text(
                'Choose 15 minutes to 24 hours',
                style: TextStyle(color: gt.textMuted, fontSize: 11),
              ),
              onTap: () => Navigator.pop(sheetContext, -1),
            ),
          ],
        ),
      ),
    );

    if (!mounted || selected == null) return;
    if (selected > 0) {
      await provider.setRefreshIntervalMinutes(selected);
      return;
    }

    final controller = TextEditingController(
      text: provider.refreshIntervalMinutes.toString(),
    );
    if (!context.mounted) return;
    final custom = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        title: Text('Custom interval', style: TextStyle(color: gt.textPrimary)),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: TextStyle(color: gt.textPrimary),
          decoration: InputDecoration(
            labelText: 'Minutes',
            helperText: 'Minimum 15, maximum 1440',
            labelStyle: TextStyle(color: gt.textMuted),
            helperStyle: TextStyle(color: gt.textMuted, fontSize: 11),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: TextStyle(color: gt.textMuted)),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 15 || value > 1440) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (mounted && custom != null) {
      await provider.setRefreshIntervalMinutes(custom);
    }
  }

  Widget _unitRow(
    BuildContext context,
    IconData icon,
    String label,
    String currentValue,
    List<String> options,
    List<String> values,
    Function(String) onChanged,
    ZenithThemeColors theme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: gt.glassWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gt.glassBorder, width: 1.0),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: gt.textSecondary),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                  fontSize: 13,
                  color: gt.textPrimary,
                  fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            ...options.map((opt) {
              final idx = options.indexOf(opt);
              final val = values[idx];
              final isSelected = currentValue == val;
              return Padding(
                padding: const EdgeInsets.only(left: 4),
                child: GestureDetector(
                  onTap: () => onChanged(val),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? theme.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      opt,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : gt.textMuted,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _reduceMotionRow(BuildContext context, ZenithThemeColors theme) {
    final themeSettings = context.watch<ThemeSettings>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: gt.glassWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gt.glassBorder, width: 1.0),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.zap, size: 18, color: gt.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Reduce Motion',
                style: TextStyle(
                    fontSize: 13,
                    color: gt.textPrimary,
                    fontWeight: FontWeight.w500),
              ),
            ),
            Switch(
              value: themeSettings.reduceMotion,
              activeThumbColor: theme.primary,
              onChanged: (v) => themeSettings.setReduceMotion(v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _brightnessRow(BuildContext context, ZenithThemeColors theme) {
    final themeSettings = context.watch<ThemeSettings>();
    final current = themeSettings.brightnessMode;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: gt.glassWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gt.glassBorder, width: 1.0),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.sunMoon, size: 18, color: gt.textSecondary),
            const SizedBox(width: 12),
            Text(
              'Appearance',
              style: TextStyle(
                  fontSize: 13,
                  color: gt.textPrimary,
                  fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            _modeBtn(
                'Dark', BrightnessMode.dark, current, themeSettings, theme),
            const SizedBox(width: 4),
            _modeBtn(
                'Light', BrightnessMode.light, current, themeSettings, theme),
            const SizedBox(width: 4),
            _modeBtn(
                'System', BrightnessMode.system, current, themeSettings, theme),
          ],
        ),
      ),
    );
  }

  Widget _threeDRow(BuildContext context, ZenithThemeColors theme) {
    final themeSettings = context.watch<ThemeSettings>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: gt.glassWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gt.glassBorder, width: 1.0),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.box, size: 18, color: gt.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '3D models',
                    style: TextStyle(
                        fontSize: 13,
                        color: gt.textPrimary,
                        fontWeight: FontWeight.w500),
                  ),
                  Text(
                    'Off by default; visible 3D can use more battery',
                    style: TextStyle(fontSize: 10, color: gt.textMuted),
                  ),
                ],
              ),
            ),
            Switch(
              value: themeSettings.enable3d,
              activeThumbColor: theme.primary,
              onChanged: (v) => themeSettings.setEnable3d(v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeBtn(
    String label,
    BrightnessMode mode,
    BrightnessMode current,
    ThemeSettings settings,
    ZenithThemeColors theme,
  ) {
    final isSelected = current == mode;
    return GestureDetector(
      onTap: () => settings.setBrightnessMode(mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? theme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : gt.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _locationRow(
    BuildContext context,
    LocationData loc,
    int index,
    bool isSelected,
    WeatherProvider provider,
    ZenithThemeColors theme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
      child: GestureDetector(
        onTap: () {
          provider.switchLocation(index);
          Navigator.pop(context);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? theme.primary.withAlpha(30) : gt.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? theme.primary.withAlpha(80) : gt.glassBorder,
              width: isSelected ? 1.2 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected ? LucideIcons.mapPin : LucideIcons.mapPin,
                size: 18,
                color: isSelected ? theme.primary : gt.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  loc.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? theme.primary : gt.textPrimary,
                  ),
                ),
              ),
              if (loc.country != null && loc.country!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    loc.country!,
                    style: TextStyle(fontSize: 11, color: gt.textMuted),
                  ),
                ),
              if (provider.savedLocations.length > 1 && !isSelected)
                GestureDetector(
                  onTap: () {
                    provider.removeLocation(index);
                    if (provider.savedLocations.length <= 1 &&
                        context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: gt.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeGrid(BuildContext context, ZenithThemeColors theme) {
    final themeSettings = context.watch<ThemeSettings>();

    final themes = [
      (
        'Midnight Aurora',
        const Color(0xFF8A2BE2),
        const Color(0xFF00FFE0),
        const Color(0xFFFF2E93),
        ZenithThemeType.midnightAurora
      ),
      (
        'Emerald Abyss',
        const Color(0xFF00A86B),
        const Color(0xFF00FF88),
        const Color(0xFF80FF00),
        ZenithThemeType.emeraldAbyss
      ),
      (
        'Solar Flare',
        const Color(0xFFD43F00),
        const Color(0xFFFFA500),
        const Color(0xFFFFCC00),
        ZenithThemeType.solarFlare
      ),
      (
        'Cyberpunk Neon',
        const Color(0xFFFF007F),
        const Color(0xFF00FFE0),
        const Color(0xFFFFFF00),
        ZenithThemeType.cyberpunkNeon
      ),
      (
        'Nothing',
        const Color(0xFFFF0000),
        const Color(0xFFFFFFFF),
        const Color(0xFF666666),
        ZenithThemeType.nothing
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.35,
        children: themes.map((t) {
          final name = t.$1;
          final prim = t.$2;
          final sec = t.$3;
          final tert = t.$4;
          final type = t.$5;
          final isSelected = themeSettings.currentThemeType == type;
          return GestureDetector(
            onTap: () => themeSettings.setTheme(type),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? prim : gt.glassBorder,
                  width: isSelected ? 1.5 : 1.0,
                ),
                color: isSelected ? prim.withAlpha(30) : gt.glassWhite,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: prim, shape: BoxShape.circle)),
                      const SizedBox(width: 4),
                      Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: sec, shape: BoxShape.circle)),
                      const SizedBox(width: 4),
                      Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: tert, shape: BoxShape.circle)),
                      const Spacer(),
                      if (isSelected)
                        Icon(LucideIcons.checkCircle, size: 16, color: prim),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? prim : gt.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _wiperRow(BuildContext context, ZenithThemeColors theme) {
    final ts = context.watch<ThemeSettings>();
    final gt = ts.isDark ? GlassTheme.dark : GlassTheme.light;
    final isWiperOff = ts.wiperFreq == WiperFrequency.off;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: GlassContainer(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(LucideIcons.wind, size: 18, color: theme.secondary),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Screen Wiper',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: gt.textPrimary,
                      ),
                    ),
                    Text(
                      isWiperOff ? 'Disabled' : 'Active during Rain & Snow',
                      style: TextStyle(fontSize: 11, color: gt.textMuted),
                    ),
                  ],
                ),
              ],
            ),
            Switch.adaptive(
              value: !isWiperOff,
              activeTrackColor: theme.primary,
              onChanged: (val) {
                ts.setShowWiper(val);
                ts.setWiperFreq(
                  val ? WiperFrequency.continuous1 : WiperFrequency.off,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _weatherShowcaseRow(BuildContext context, ZenithThemeColors theme) {
    final ts = context.watch<ThemeSettings>();
    final gt = ts.isDark ? GlassTheme.dark : GlassTheme.light;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showWeatherShowcaseDialog(context),
        child: GlassContainer(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  size: 20,
                  color: theme.secondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Weather Visual Simulator',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: gt.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Interactive live preview of Rain, Snow, Storm, Fog & Sun',
                      style: TextStyle(
                        fontSize: 11,
                        color: gt.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: gt.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWeatherShowcaseDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _WeatherShowcaseSheet(),
    );
  }
}

class _WeatherShowcaseSheet extends StatefulWidget {
  const _WeatherShowcaseSheet();

  @override
  State<_WeatherShowcaseSheet> createState() => _WeatherShowcaseSheetState();
}

class _WeatherShowcaseSheetState extends State<_WeatherShowcaseSheet> {
  int _selectedCode = 63; // Default Rain
  bool _isDay = true;
  final double _temp = 18.0;

  static const _options = [
    {
      'name': 'Clear Day',
      'code': 0,
      'day': true,
      'icon': Icons.wb_sunny_rounded
    },
    {
      'name': 'Celestial Night',
      'code': 0,
      'day': false,
      'icon': Icons.nightlight_round
    },
    {
      'name': 'Volumetric Clouds',
      'code': 3,
      'day': true,
      'icon': Icons.cloud_rounded
    },
    {
      'name': 'Downpour Rain',
      'code': 63,
      'day': true,
      'icon': Icons.umbrella_rounded
    },
    {
      'name': 'Lightning Storm',
      'code': 95,
      'day': false,
      'icon': Icons.flash_on_rounded
    },
    {
      'name': 'Crystalline Snow',
      'code': 73,
      'day': false,
      'icon': Icons.ac_unit_rounded
    },
    {
      'name': 'Volumetric Fog',
      'code': 45,
      'day': true,
      'icon': Icons.cloud_queue_rounded
    },
  ];

  @override
  Widget build(BuildContext context) {
    final ts = context.watch<ThemeSettings>();
    final isDark = ts.isDark;
    final gt = isDark ? GlassTheme.dark : GlassTheme.light;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF121824) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white38,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded,
                        color: ts.colors.secondary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Weather Visual Simulator',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: gt.textPrimary,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  color: gt.textMuted,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Option Chips List
          SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _options.length,
              itemBuilder: (context, idx) {
                final opt = _options[idx];
                final isSelected =
                    opt['code'] == _selectedCode && opt['day'] == _isDay;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(opt['icon'] as IconData,
                        size: 14,
                        color: isSelected ? Colors.white : gt.textSecondary),
                    label: Text(opt['name'] as String),
                    selected: isSelected,
                    selectedColor: ts.colors.primary,
                    onSelected: (val) {
                      setState(() {
                        _selectedCode = opt['code'] as int;
                        _isDay = opt['day'] as bool;
                      });
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Bounded Weather Visual Canvas
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: ts.colors.secondary.withValues(alpha: 0.3),
                    width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  WeatherAnimations(
                    weatherCode: _selectedCode,
                    isDay: _isDay,
                    theme: ts.colors,
                    temperature: _temp,
                    windSpeed: 15,
                    enable3d: ts.enable3d,
                    showWiper: ts.wiperFreq != WiperFrequency.off,
                  ),
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'LIVE ANIMATION PREVIEW',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                Text(
                  'Weather',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: gt.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '0.95 Beta',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: gt.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
