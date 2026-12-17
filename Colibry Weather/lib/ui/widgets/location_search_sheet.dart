import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/location_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/weather_api_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class LocationSearchSheet extends StatefulWidget {
  const LocationSearchSheet({super.key});

  @override
  State<LocationSearchSheet> createState() => _LocationSearchSheetState();
}

class _LocationSearchSheetState extends State<LocationSearchSheet> {
  final _searchController = TextEditingController();
  final _apiService = OpenMeteoApiService();
  List<LocationData> _results = [];
  bool _isSearching = false;
  String? _error;
  Timer? _searchDebounce;
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchTextChanged);
  }

  void _onSearchTextChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchGeneration++;
    _searchController.removeListener(_onSearchTextChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _scheduleSearch(String query) {
    _searchDebounce?.cancel();
    final generation = ++_searchGeneration;
    final trimmed = query.trim();

    if (trimmed.length < 2) {
      if (mounted) {
        setState(() {
          _results = [];
          _isSearching = false;
          _error = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isSearching = true;
        _error = null;
      });
    }

    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_search(trimmed, generation));
    });
  }

  Future<void> _search(String query, int generation) async {
    if (!mounted || generation != _searchGeneration) return;

    try {
      final results = await _apiService.searchCities(query);
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _results = results;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _error = e.toString();
        _isSearching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().colors;
    final provider = context.watch<WeatherProvider>();

    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0x40FFFFFF),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Search Cities',
              style: ZenithTextStyles.titleSmall(context).copyWith(
                color: theme.secondary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: _scheduleSearch,
              style: GoogleFonts.outfit(
                fontSize: 16,
                color: GlassColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Type city name...',
                hintStyle: GoogleFonts.outfit(
                  fontSize: 16,
                  color: GlassColors.textMuted,
                ),
                prefixIcon: const Icon(LucideIcons.search,
                    color: GlassColors.textMuted, size: 18),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(LucideIcons.x,
                            size: 18, color: GlassColors.textMuted),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
                filled: true,
                fillColor: GlassColors.glassWhite,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                      color: GlassColors.glassBorder, width: 1.0),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                      color: GlassColors.glassBorder, width: 1.0),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: theme.primary, width: 1.2),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_isSearching)
            const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _error!,
                style: ZenithTextStyles.bodySmall(context)
                    .copyWith(color: Colors.redAccent),
              ),
            ),
          if (!_isSearching && _results.isNotEmpty)
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: _results.length,
                separatorBuilder: (_, __) => const SizedBox(height: 2),
                itemBuilder: (context, index) {
                  final loc = _results[index];
                  return _buildLocationRow(context, loc, provider, theme);
                },
              ),
            ),
          if (!_isSearching &&
              _results.isEmpty &&
              _searchController.text.length >= 2)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No results found',
                style: ZenithTextStyles.bodySmall(context),
              ),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildLocationRow(
    BuildContext context,
    LocationData location,
    WeatherProvider provider,
    ZenithThemeColors theme,
  ) {
    final isSaved = provider.savedLocations.any(
      (l) =>
          (l.latitude - location.latitude).abs() < 0.001 &&
          (l.longitude - location.longitude).abs() < 0.001,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isSaved
            ? null
            : () {
                provider.addLocation(location);
                Navigator.pop(context);
              },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSaved ? theme.primary.withAlpha(30) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isSaved
                ? Border.all(color: theme.primary.withAlpha(60), width: 1.2)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.mapPin,
                size: 18,
                color: isSaved ? theme.primary : GlassColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      location.name,
                      style: ZenithTextStyles.bodyLarge(context).copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (location.country != null || location.admin1 != null)
                      Text(
                        [location.admin1, location.country]
                            .where((s) => s != null && s.isNotEmpty)
                            .join(', '),
                        style: ZenithTextStyles.bodySmall(context),
                      ),
                  ],
                ),
              ),
              if (isSaved)
                Icon(LucideIcons.check, size: 18, color: theme.primary)
              else
                const Icon(LucideIcons.plus,
                    size: 18, color: GlassColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
