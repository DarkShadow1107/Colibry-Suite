import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class WeatherMapSheet extends StatefulWidget {
  const WeatherMapSheet({super.key});

  @override
  State<WeatherMapSheet> createState() => _WeatherMapSheetState();
}

class _WeatherMapSheetState extends State<WeatherMapSheet> {
  final MapController _mapController = MapController();
  double _currentZoom = 9.0;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;
    final loc = provider.currentLocation;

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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Weather Map',
                  style: ZenithTextStyles.titleSmall(context).copyWith(
                    color: theme.secondary,
                  ),
                ),
                if (loc != null)
                  Text(
                    loc.name,
                    style: ZenithTextStyles.bodySmall(context),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            height: 320,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: GlassColors.glassBorder, width: 1.0),
            ),
            clipBehavior: Clip.antiAlias,
            child: loc == null
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: LatLng(loc.latitude, loc.longitude),
                          initialZoom: _currentZoom,
                          minZoom: 2,
                          maxZoom: 18,
                          onPositionChanged: (pos, hasGesture) {
                            if (hasGesture && pos.zoom != _currentZoom) {
                              setState(() => _currentZoom = pos.zoom);
                            }
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.colibry.weather',
                            maxZoom: 19,
                            tileBuilder: (context, child, tile) =>
                                ColorFiltered(
                              colorFilter: theme.isNothing
                                  ? const ColorFilter.matrix(<double>[
                                      0.2,
                                      0,
                                      0,
                                      0,
                                      0,
                                      0,
                                      0.2,
                                      0,
                                      0,
                                      0,
                                      0,
                                      0,
                                      0.2,
                                      0,
                                      0,
                                      0,
                                      0,
                                      0,
                                      1,
                                      0,
                                    ])
                                  : const ColorFilter.matrix(<double>[
                                      0.6,
                                      0,
                                      0,
                                      0,
                                      0.1,
                                      0,
                                      0.6,
                                      0,
                                      0,
                                      0.1,
                                      0,
                                      0,
                                      0.6,
                                      0,
                                      0.15,
                                      0,
                                      0,
                                      0,
                                      1,
                                      0,
                                    ]),
                              child: child,
                            ),
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(loc.latitude, loc.longitude),
                                width: 56,
                                height: 56,
                                alignment: Alignment.topCenter,
                                child: _MapPin(color: theme.primary),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Column(
                          children: [
                            _mapButton(
                              icon: LucideIcons.plus,
                              onTap: () {
                                final newZoom =
                                    (_currentZoom + 1).clamp(2.0, 18.0);
                                _mapController.move(
                                  _mapController.camera.center,
                                  newZoom,
                                );
                                setState(() => _currentZoom = newZoom);
                              },
                            ),
                            const SizedBox(height: 4),
                            _mapButton(
                              icon: LucideIcons.minus,
                              onTap: () {
                                final newZoom =
                                    (_currentZoom - 1).clamp(2.0, 18.0);
                                _mapController.move(
                                  _mapController.camera.center,
                                  newZoom,
                                );
                                setState(() => _currentZoom = newZoom);
                              },
                            ),
                            const SizedBox(height: 4),
                            _mapButton(
                              icon: LucideIcons.crosshair,
                              onTap: () {
                                _mapController.move(
                                  LatLng(loc.latitude, loc.longitude),
                                  _currentZoom,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Map data © OpenStreetMap contributors',
              style: ZenithTextStyles.bodySmall(context).copyWith(
                fontSize: 9,
                color: GlassColors.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _mapButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: GlassColors.backgroundCard.withAlpha(220),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: GlassColors.glassBorder, width: 1.0),
        ),
        child: Icon(icon, size: 16, color: GlassColors.textPrimary),
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  final Color color;
  const _MapPin({required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withAlpha(120),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(
            LucideIcons.mapPin,
            size: 14,
            color: Colors.white,
          ),
        ),
        Container(
          width: 2,
          height: 6,
          color: color,
        ),
      ],
    );
  }
}
