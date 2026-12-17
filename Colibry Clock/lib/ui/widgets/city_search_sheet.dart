import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/world_city.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class CitySearchSheet extends StatefulWidget {
  final List<WorldCity> existingCities;
  final Function(WorldCity) onCityAdded;

  const CitySearchSheet({
    super.key,
    required this.existingCities,
    required this.onCityAdded,
  });

  @override
  State<CitySearchSheet> createState() => _CitySearchSheetState();
}

class _CitySearchSheetState extends State<CitySearchSheet> {
  final _searchController = TextEditingController();
  List<WorldCity> _filteredCities = [];

  @override
  void initState() {
    super.initState();
    _filteredCities = WorldCity.presetCities()
        .where((c) => !widget.existingCities.any((e) => e.name == c.name))
        .toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filter(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredCities = WorldCity.presetCities()
            .where((c) => !widget.existingCities.any((e) => e.name == c.name))
            .toList();
      } else {
        _filteredCities = WorldCity.presetCities()
            .where((c) =>
                !widget.existingCities.any((e) => e.name == c.name) &&
                c.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 16),
          Text('ADD CITY',
              style:
                  GlassTextStyles.labelSmall.copyWith(color: theme.secondary)),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GlassColors.glassBorder),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: _filter,
              style: GlassTextStyles.bodyMedium
                  .copyWith(color: GlassColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search cities...',
                hintStyle: GlassTextStyles.bodyMedium
                    .copyWith(color: GlassColors.textMuted),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: InputBorder.none,
                prefixIcon: const Icon(Icons.search,
                    color: GlassColors.textMuted, size: 18),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 320,
            child: _filteredCities.isEmpty
                ? Center(
                    child: Text('No cities found',
                        style: GlassTextStyles.bodyMedium),
                  )
                : ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: _filteredCities.length,
                    itemBuilder: (context, index) {
                      final city = _filteredCities[index];
                      return GestureDetector(
                        onTap: () {
                          widget.onCityAdded(city);
                          Navigator.pop(context);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: GlassColors.glassWhite,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: GlassColors.glassBorder),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: city.isDaytime
                                      ? GlassColors.accentOrange
                                      : GlassColors.accentPurple,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  city.name,
                                  style: GlassTextStyles.bodyMedium
                                      .copyWith(color: GlassColors.textPrimary),
                                ),
                              ),
                              Text(
                                city.country,
                                style: GlassTextStyles.bodySmall,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                WorldCity.formatUtcOffset(
                                    city.liveOffsetMinutes),
                                style: GlassTextStyles.bodySmall
                                    .copyWith(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
