import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/theme_settings.dart';
import '../../utils/glb_asset_validator.dart';
import '../theme/colors.dart';
import 'glass_container.dart';
import 'resilient_glb_viewer.dart';

class PlanetData {
  final String name;
  final String assetPath;
  final String type;
  final String avgTemp;
  final String tempRange;
  final String pressure;
  final String atmosphere;
  final String weatherPhenomenon;
  final String distanceSun;
  final String dayLength;
  final String diameter;
  final String mass;
  final String surfaceGravity;
  final String moonsCount;
  final Color accentColor;
  final String wikiUrl;
  final String? cameraOrbit;
  final String? fieldOfView;
  final String? cameraTarget;
  final double exposureVal;

  const PlanetData({
    required this.name,
    required this.assetPath,
    required this.type,
    required this.avgTemp,
    required this.tempRange,
    required this.pressure,
    required this.atmosphere,
    required this.weatherPhenomenon,
    required this.distanceSun,
    required this.dayLength,
    required this.diameter,
    required this.mass,
    required this.surfaceGravity,
    required this.moonsCount,
    required this.accentColor,
    required this.wikiUrl,
    this.cameraOrbit,
    this.fieldOfView,
    this.cameraTarget,
    this.exposureVal = 1.25,
  });
}

class PlanetWeatherSheet extends StatefulWidget {
  const PlanetWeatherSheet({super.key});

  @override
  State<PlanetWeatherSheet> createState() => _PlanetWeatherSheetState();
}

class _PlanetWeatherSheetState extends State<PlanetWeatherSheet> {
  int _selectedIndex = 0; // Default to Sun
  bool _autoRotate = false;

  static final List<PlanetData> _planets = [
    const PlanetData(
      name: 'Sun',
      assetPath: GlbAssetPaths.sun,
      type: 'Yellow Dwarf Star (G2V)',
      avgTemp: '5,500 °C',
      tempRange: '15,000,000 °C Core to 5,500 °C Surface',
      pressure: '2.5 × 10¹¹ atm (Core)',
      atmosphere: '73.4% Hydrogen, 24.8% Helium, Plasma',
      weatherPhenomenon:
          'Solar flares, coronal mass ejections, sunspots & 1.6M km/h solar winds.',
      distanceSun: '0 km (System Center)',
      dayLength: '27 Earth Days',
      diameter: '1,392,700 km (109x Earth)',
      mass: '1.989 × 10³⁰ kg (333,000x Earth)',
      surfaceGravity: '274 m/s² (28x Earth)',
      moonsCount: '8 Planets + 5 Dwarf Planets',
      accentColor: Color(0xFFFF9F1A),
      wikiUrl: 'https://en.wikipedia.org/wiki/Sun',
      cameraOrbit: '0deg 75deg 180%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 0.7,
    ),
    const PlanetData(
      name: 'Moon',
      assetPath: GlbAssetPaths.moon,
      type: 'Natural Satellite',
      avgTemp: '-20 °C',
      tempRange: '-130 °C Night to 120 °C Day',
      pressure: '3 × 10⁻¹⁵ atm (Exosphere)',
      atmosphere: 'Trace Helium, Neon, Hydrogen, Argon',
      weatherPhenomenon:
          'Lunar maria basalt plains, Tycho crater rays & 250 °C thermal swings.',
      distanceSun: '149.6M km (384,400 km from Earth)',
      dayLength: '27.3 Earth Days (Tidally Locked)',
      diameter: '3,474 km (0.27x Earth)',
      mass: '7.34 × 10²² kg (0.012x Earth)',
      surfaceGravity: '1.62 m/s² (0.166x Earth)',
      moonsCount: '0 (Orbits Earth)',
      accentColor: Color(0xFFE0E0E0),
      wikiUrl: 'https://en.wikipedia.org/wiki/Moon',
      cameraOrbit: '0deg 75deg 170%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Mercury',
      assetPath: GlbAssetPaths.mercury,
      type: 'Terrestrial Planet',
      avgTemp: '167 °C',
      tempRange: '-180 °C to 430 °C',
      pressure: '~0 Pa (Exosphere)',
      atmosphere: 'Trace Sodium, Oxygen, Hydrogen',
      weatherPhenomenon:
          'Extreme day-to-night temperature swings of over 600 °C.',
      distanceSun: '57.9M km',
      dayLength: '59 Earth Days',
      diameter: '4,879 km',
      mass: '3.30 × 10²³ kg',
      surfaceGravity: '3.7 m/s²',
      moonsCount: '0 Moons',
      accentColor: Color(0xFFAAA69D),
      wikiUrl: 'https://en.wikipedia.org/wiki/Mercury_(planet)',
      cameraOrbit: '0deg 75deg 170%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Venus',
      assetPath: GlbAssetPaths.venus,
      type: 'Terrestrial / Greenhouse',
      avgTemp: '464 °C',
      tempRange: '462 °C to 470 °C',
      pressure: '92 atm (9.3 MPa)',
      atmosphere: '96.5% Carbon Dioxide, 3.5% Nitrogen',
      weatherPhenomenon:
          'Runaway greenhouse effect, sulfuric acid clouds & super-rotating winds.',
      distanceSun: '108.2M km',
      dayLength: '243 Earth Days',
      diameter: '12,104 km',
      mass: '4.87 × 10²⁴ kg',
      surfaceGravity: '8.87 m/s²',
      moonsCount: '0 Moons',
      accentColor: Color(0xFFFFB142),
      wikiUrl: 'https://en.wikipedia.org/wiki/Venus',
      cameraOrbit: '0deg 75deg 180%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Earth',
      assetPath: GlbAssetPaths.earth,
      type: 'Habitable World',
      avgTemp: '15 °C',
      tempRange: '-89 °C to 56.7 °C',
      pressure: '1 atm (101.3 kPa)',
      atmosphere: '78% Nitrogen, 21% Oxygen, Water Vapor',
      weatherPhenomenon:
          'Active hydrological cycle, hurricanes, blizzards & aurora borealis.',
      distanceSun: '149.6M km',
      dayLength: '24 Hours',
      diameter: '12,742 km',
      mass: '5.97 × 10²⁴ kg',
      surfaceGravity: '9.81 m/s²',
      moonsCount: '1 Moon',
      accentColor: Color(0xFF34ACE0),
      wikiUrl: 'https://en.wikipedia.org/wiki/Earth',
      cameraOrbit: '0deg 75deg 180%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Mars',
      assetPath: GlbAssetPaths.mars,
      type: 'Desert World',
      avgTemp: '-63 °C',
      tempRange: '-125 °C to 20 °C',
      pressure: '0.006 atm (610 Pa)',
      atmosphere: '95% CO2, 2.6% N2, 1.9% Argon',
      weatherPhenomenon:
          'Planet-wide red dust storms lasting months & CO2 ice cap sublimation.',
      distanceSun: '227.9M km',
      dayLength: '24.6 Hours',
      diameter: '6,779 km',
      mass: '6.42 × 10²³ kg',
      surfaceGravity: '3.72 m/s²',
      moonsCount: '2 Moons (Phobos & Deimos)',
      accentColor: Color(0xFFFF5252),
      wikiUrl: 'https://en.wikipedia.org/wiki/Mars',
      cameraOrbit: '0deg 75deg 180%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Jupiter',
      assetPath: GlbAssetPaths.jupiter,
      type: 'Gas Giant',
      avgTemp: '-110 °C',
      tempRange: '-145 °C cloud tops',
      pressure: '>1000 atm (Interior)',
      atmosphere: '89% Hydrogen, 10% Helium, Ammonia',
      weatherPhenomenon:
          'The Great Red Spot: an anticyclonic storm larger than Earth raging for 300+ yrs.',
      distanceSun: '778.5M km',
      dayLength: '9.9 Hours',
      diameter: '142,984 km',
      mass: '1.90 × 10²⁷ kg (318x Earth)',
      surfaceGravity: '24.79 m/s²',
      moonsCount: '95 Confirmed Moons',
      accentColor: Color(0xFFFF793F),
      wikiUrl: 'https://en.wikipedia.org/wiki/Jupiter',
      cameraOrbit: '0deg 75deg 210%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Saturn',
      assetPath: GlbAssetPaths.saturn,
      type: 'Ringed Gas Giant',
      avgTemp: '-140 °C',
      tempRange: '-178 °C cloud tops',
      pressure: '>100 atm',
      atmosphere: '96% Hydrogen, 3% Helium, Methane',
      weatherPhenomenon:
          'Hexagonal polar wave storm & spectacular ring system composed of pure ice.',
      distanceSun: '1.43B km',
      dayLength: '10.7 Hours',
      diameter: '120,536 km',
      mass: '5.68 × 10²⁶ kg (95x Earth)',
      surfaceGravity: '10.44 m/s²',
      moonsCount: '146 Confirmed Moons',
      accentColor: Color(0xFFF7B731),
      wikiUrl: 'https://en.wikipedia.org/wiki/Saturn',
      cameraOrbit: '0deg 75deg 260%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Uranus',
      assetPath: GlbAssetPaths.uranus,
      type: 'Ice Giant',
      avgTemp: '-195 °C',
      tempRange: '-224 °C record cold',
      pressure: '>100 atm',
      atmosphere: '83% Hydrogen, 15% Helium, 2% Methane',
      weatherPhenomenon:
          'Extreme 98° axial tilt creating 42-year long seasonal light & darkness.',
      distanceSun: '2.87B km',
      dayLength: '17.2 Hours',
      diameter: '50,724 km',
      mass: '8.68 × 10²⁵ kg (14.5x Earth)',
      surfaceGravity: '8.69 m/s²',
      moonsCount: '28 Confirmed Moons',
      accentColor: Color(0xFF70A1FF),
      wikiUrl: 'https://en.wikipedia.org/wiki/Uranus',
      cameraOrbit: '0deg 75deg 190%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Neptune',
      assetPath: GlbAssetPaths.neptune,
      type: 'Ice Giant',
      avgTemp: '-201 °C',
      tempRange: '-218 °C cloud tops',
      pressure: '>100 atm',
      atmosphere: '80% Hydrogen, 19% Helium, Methane',
      weatherPhenomenon:
          'Fastest winds in the Solar System exceeding 2,100 km/h and Great Dark Spots.',
      distanceSun: '4.50B km',
      dayLength: '16.1 Hours',
      diameter: '49,244 km',
      mass: '1.02 × 10²⁶ kg (17x Earth)',
      surfaceGravity: '11.15 m/s²',
      moonsCount: '16 Confirmed Moons',
      accentColor: Color(0xFF1E90FF),
      wikiUrl: 'https://en.wikipedia.org/wiki/Neptune',
      cameraOrbit: '0deg 75deg 190%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
    const PlanetData(
      name: 'Pluto',
      assetPath: GlbAssetPaths.pluto,
      type: 'Icy Dwarf World',
      avgTemp: '-229 °C',
      tempRange: '-240 °C to -218 °C',
      pressure: '1 Pa (Seasonal)',
      atmosphere: 'Nitrogen, Methane, Carbon Monoxide',
      weatherPhenomenon:
          'Glaciers of nitrogen ice & seasonal atmosphere that freezes onto the surface.',
      distanceSun: '5.91B km',
      dayLength: '6.4 Earth Days',
      diameter: '2,376 km',
      mass: '1.30 × 10²² kg',
      surfaceGravity: '0.62 m/s²',
      moonsCount: '5 Moons (Charon, Styx, Nix, Kerberos, Hydra)',
      accentColor: Color(0xFFD1CCC0),
      wikiUrl: 'https://en.wikipedia.org/wiki/Pluto',
      cameraOrbit: '0deg 75deg 170%',
      fieldOfView: '30deg',
      cameraTarget: 'auto auto auto',
      exposureVal: 1.0,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final isDark = themeSettings.isDark;
    final gt = isDark ? GlassTheme.dark : GlassTheme.light;
    final activePlanet = _planets[_selectedIndex];
    final shouldAutoRotate = _autoRotate &&
        themeSettings.enable3d &&
        !themeSettings.reduceMotion &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0D0F18) : const Color(0xFFF0F4F8),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag Indicator
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: gt.textMuted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: activePlanet.accentColor.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.public_rounded,
                    color: activePlanet.accentColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Interplanetary Weather',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: gt.textPrimary,
                        ),
                      ),
                      Text(
                        '3D Solar System Atmospheric Explorer',
                        style: TextStyle(
                          fontSize: 12,
                          color: gt.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    shouldAutoRotate
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_fill,
                    color: activePlanet.accentColor,
                  ),
                  onPressed: () {
                    setState(() {
                      _autoRotate = !_autoRotate;
                    });
                  },
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: gt.textPrimary),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // Horizontal Planet Selector Pills
          SizedBox(
            height: 46,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: _planets.length,
              itemBuilder: (context, index) {
                final planet = _planets[index];
                final isSelected = index == _selectedIndex;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      setState(() {
                        _selectedIndex = index;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? planet.accentColor : gt.glassWhite,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.6)
                              : gt.glassBorder,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: Text(
                        planet.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected ? Colors.black : gt.textPrimary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Main Scrollable View with Pure 3D GLB Canvas & Stats
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Pure 3D GLB Viewer Canvas (ModelViewer)
                  Container(
                    height: 280,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black38 : Colors.black12,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: activePlanet.accentColor.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ResilientGlbViewer(
                      key: ValueKey(
                          '${activePlanet.assetPath}-$shouldAutoRotate-${activePlanet.cameraOrbit}'),
                      assetPath: activePlanet.assetPath,
                      alt: activePlanet.name,
                      enabled: themeSettings.enable3d,
                      reduceMotion: themeSettings.reduceMotion,
                      autoRotate: _autoRotate,
                      cameraControls: true,
                      autoRotateDelay: 0,
                      rotationPerSecond: '15deg',
                      cameraOrbit:
                          activePlanet.cameraOrbit ?? '0deg 75deg 140%',
                      fieldOfView: activePlanet.fieldOfView ?? '30deg',
                      cameraTarget:
                          activePlanet.cameraTarget ?? 'auto auto auto',
                      exposure: activePlanet.exposureVal,
                      shadowIntensity: activePlanet.name == 'Sun' ? 0.0 : 0.5,
                      shadowSoftness: 0.4,
                      environmentImage: 'legacy',
                      backgroundColor: Colors.transparent,
                      fallback: _PlanetModelFallback(
                        name: activePlanet.name,
                        accent: activePlanet.accentColor,
                        isDark: isDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Planet Title & Overview Card
                  GlassContainer(
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    activePlanet.name,
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.bold,
                                      color: gt.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    activePlanet.type,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: gt.textMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                activePlanet.avgTemp,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: activePlanet.accentColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Temp Range: ${activePlanet.tempRange}',
                            style: TextStyle(
                              fontSize: 12,
                              color: gt.textMuted,
                            ),
                          ),
                          const Divider(height: 24),

                          // Weather Phenomenon Highlight
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 20,
                                color: activePlanet.accentColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  activePlanet.weatherPhenomenon,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: gt.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Detailed Astronomical Metrics Grid
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.aspect_ratio_rounded,
                          label: 'Diameter',
                          value: activePlanet.diameter,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.scale_rounded,
                          label: 'Mass',
                          value: activePlanet.mass,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.fitness_center_rounded,
                          label: 'Surface Gravity',
                          value: activePlanet.surfaceGravity,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.brightness_3_rounded,
                          label: 'Moons / Satellites',
                          value: activePlanet.moonsCount,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.compress_rounded,
                          label: 'Surface Pressure',
                          value: activePlanet.pressure,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.air_rounded,
                          label: 'Atmosphere',
                          value: activePlanet.atmosphere,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.straighten_rounded,
                          label: 'Dist. from Sun',
                          value: activePlanet.distanceSun,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricCard(
                          context,
                          gt,
                          icon: Icons.timer_rounded,
                          label: 'Solar Day',
                          value: activePlanet.dayLength,
                          accent: activePlanet.accentColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Wikipedia Link Card Section ("more here")
                  GlassContainer(
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.open_in_new_rounded,
                                  size: 18, color: activePlanet.accentColor),
                              const SizedBox(width: 8),
                              Text(
                                'More details here',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: gt.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Explore comprehensive astronomical characteristics, orbital mechanics, and atmospheric details for ${activePlanet.name} on Wikipedia.',
                            style: TextStyle(
                                fontSize: 12,
                                color: gt.textMuted,
                                height: 1.35),
                          ),
                          const SizedBox(height: 14),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                              final uri = Uri.parse(activePlanet.wikiUrl);
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(uri,
                                    mode: LaunchMode.externalApplication);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: activePlanet.accentColor
                                    .withValues(alpha: 0.20),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: activePlanet.accentColor
                                        .withValues(alpha: 0.6),
                                    width: 1.0),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Read about ${activePlanet.name} on Wikipedia (EN)',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: gt.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(Icons.arrow_outward_rounded,
                                      size: 16,
                                      color: activePlanet.accentColor),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(
    BuildContext context,
    GlassTheme gt, {
    required IconData icon,
    required String label,
    required String value,
    required Color accent,
  }) {
    return GlassContainer(
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: accent),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: gt.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: gt.textPrimary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanetModelFallback extends StatelessWidget {
  final String name;
  final Color accent;
  final bool isDark;

  const _PlanetModelFallback({
    required this.name,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PlanetModelFallbackPainter(accent: accent, isDark: isDark),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.public_rounded,
                size: 72, color: accent.withValues(alpha: 0.9)),
            const SizedBox(height: 8),
            Text(
              name,
              style: TextStyle(
                color: isDark ? Colors.white70 : Colors.black54,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanetModelFallbackPainter extends CustomPainter {
  final Color accent;
  final bool isDark;

  const _PlanetModelFallbackPainter(
      {required this.accent, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.28;
    canvas.drawCircle(
      center,
      radius * 1.7,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: isDark ? 0.28 : 0.16),
            accent.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.7)),
    );
  }

  @override
  bool shouldRepaint(_PlanetModelFallbackPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.isDark != isDark;
}
