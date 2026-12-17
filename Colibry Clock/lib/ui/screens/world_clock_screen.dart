import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/world_city.dart';
import '../../providers/clock_provider.dart';
import '../../services/settings_service.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/world_city_tile.dart';
import '../../ui/widgets/city_search_sheet.dart';

class WorldClockScreen extends StatefulWidget {
  const WorldClockScreen({super.key});

  @override
  State<WorldClockScreen> createState() => _WorldClockScreenState();
}

class _WorldClockScreenState extends State<WorldClockScreen> {
  final List<WorldCity> _cities = [];
  Future<void> _saveQueue = Future<void>.value();
  bool _citiesDirty = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCities());
  }

  Future<void> _loadCities() async {
    final saved = await SettingsService.loadWorldCities();
    if (!mounted) return;
    setState(() {
      if (_citiesDirty) {
        final existing = _cities.map((city) => city.id).toSet();
        _cities.insertAll(
          0,
          saved.where((city) => existing.add(city.id)),
        );
      } else {
        _cities
          ..clear()
          ..addAll(saved);
      }
    });
  }

  void _saveCities() {
    final snapshot = List<WorldCity>.unmodifiable(_cities);
    _saveQueue =
        _saveQueue.then((_) => SettingsService.saveWorldCities(snapshot));
  }

  void _addCity(WorldCity city) {
    if (_cities.any((existing) => existing.id == city.id)) {
      return;
    }
    setState(() {
      _cities.add(city);
      _citiesDirty = true;
    });
    _saveCities();
  }

  void _removeCity(int index) {
    setState(() {
      _cities.removeAt(index);
      _citiesDirty = true;
    });
    _saveCities();
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final item = _cities.removeAt(oldIndex);
      _cities.insert(newIndex, item);
      _citiesDirty = true;
    });
    _saveCities();
  }

  void _showSearch() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CitySearchSheet(
        existingCities: _cities,
        onCityAdded: _addCity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild city tiles from the shared clock cadence instead of running a
    // frame-rate ticker for this tab.
    context.watch<ClockProvider>();
    final theme = context.watch<ThemeSettings>().currentTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.primary,
                            gradient: theme.gradientPrimaryToSecondary(),
                            boxShadow: [
                              BoxShadow(
                                  color: theme.secondary.withValues(alpha: 0.3),
                                  blurRadius: 10)
                            ],
                          ),
                          child: const Icon(Icons.public_rounded,
                              size: 20, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Text('WORLD CLOCK',
                            style: GlassTextStyles.titleMedium.copyWith(
                              color: theme.secondary,
                              letterSpacing: 2.0,
                            )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _cities.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.public_off_rounded,
                                    size: 48, color: GlassColors.textMuted),
                                const SizedBox(height: 12),
                                Text('No cities added',
                                    style: GlassTextStyles.bodyLarge.copyWith(
                                        color: GlassColors.textMuted)),
                                Text('Tap + to add cities',
                                    style: GlassTextStyles.bodySmall),
                              ],
                            ),
                          )
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 80),
                            physics: const BouncingScrollPhysics(),
                            itemCount: _cities.length,
                            onReorder: _onReorder,
                            proxyDecorator: (child, index, animation) => child,
                            itemBuilder: (context, index) {
                              return Padding(
                                key: ValueKey(_cities[index].id),
                                padding: const EdgeInsets.only(bottom: 8),
                                child: WorldCityTile(
                                  city: _cities[index],
                                  showDelete: true,
                                  onDelete: () => _removeCity(index),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _showSearch,
                  child: Container(
                    width: 48,
                    height: 48,
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.primary,
                      boxShadow: [
                        BoxShadow(
                            color: theme.primary.withValues(alpha: 0.4),
                            blurRadius: 12)
                      ],
                    ),
                    child: const Icon(Icons.add_rounded,
                        color: Colors.white, size: 24),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
