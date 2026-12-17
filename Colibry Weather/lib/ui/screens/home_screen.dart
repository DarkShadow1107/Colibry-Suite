import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/location_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../widgets/animated_gradient_bg.dart';
import '../widgets/current_weather_card.dart';
import '../widgets/hourly_forecast_row.dart';
import '../widgets/daily_forecast_tile.dart';
import '../widgets/weather_detail_grid.dart';
import '../widgets/air_quality_card.dart';
import '../widgets/sunrise_sunset_card.dart';
import '../widgets/precipitation_chart.dart';
import '../widgets/wind_compass.dart';
import '../widgets/temperature_graph.dart';
import '../widgets/uv_index_card.dart';
import '../widgets/weather_impact_card.dart';
import '../widgets/weather_warnings_bar.dart';
import '../widgets/moon_phase_card.dart';
import '../widgets/planet_weather_sheet.dart';
import 'settings_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedGradientBg(
        child: SafeArea(
          child: _HomeContent(),
        ),
      ),
    );
  }
}

class _HomeContent extends StatefulWidget {
  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  late PageController _pageController;
  bool _pageSyncScheduled = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  GlassTheme get gt =>
      context.read<ThemeSettings>().isDark ? GlassTheme.dark : GlassTheme.light;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;
    _syncPageController(provider);

    if (provider.weatherState == LoadingState.loading &&
        provider.currentWeather == null &&
        provider.locationCount == 0) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              strokeWidth: 2,
              color: gt.textPrimary,
            ),
            const SizedBox(height: 16),
            Text(
              'Loading weather...',
              style: TextStyle(
                fontSize: 14,
                color: gt.textMuted,
              ),
            ),
          ],
        ),
      );
    }

    if (provider.weatherState == LoadingState.error &&
        provider.currentWeather == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.cloudOff, size: 48, color: gt.textMuted),
              const SizedBox(height: 16),
              Text(
                'Unable to load weather data',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: gt.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                provider.errorMessage ?? 'Unknown error',
                style: TextStyle(
                  fontSize: 13,
                  color: gt.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => provider.refreshWeather(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  minimumSize: const Size.fromHeight(44),
                ),
                child: const Text(
                  'Retry',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        _buildHeader(context, provider, theme),
        if (provider.locationCount > 1) _buildPageIndicator(provider, theme),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: provider.locationCount,
            onPageChanged: (i) => provider.switchLocation(i),
            itemBuilder: (context, index) => _CityWeatherPage(index: index),
          ),
        ),
      ],
    );
  }

  void _syncPageController(WeatherProvider provider) {
    if (provider.locationCount == 0) return;
    final target = provider.selectedLocationIndex
        .clamp(0, provider.locationCount - 1)
        .toInt();
    final current =
        (_pageController.hasClients ? _pageController.page?.round() : null) ??
            _pageController.initialPage;
    if (current == target || _pageSyncScheduled) return;

    _pageSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pageSyncScheduled = false;
      if (!mounted) return;
      if (!_pageController.hasClients) {
        _syncPageController(provider);
        return;
      }
      final page = provider.selectedLocationIndex
          .clamp(0, provider.locationCount - 1)
          .toInt();
      _pageController.jumpToPage(page);
    });
  }

  Widget _buildHeader(
    BuildContext context,
    WeatherProvider provider,
    ZenithThemeColors theme,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Weather',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: theme.secondary,
              letterSpacing: 0.5,
            ),
          ),
          Row(
            children: [
              GestureDetector(
                onTap: () => _showSheet(context, const PlanetWeatherSheet()),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.primary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: theme.secondary.withValues(alpha: 0.5),
                        width: 1.0),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.globe, size: 15, color: theme.secondary),
                      const SizedBox(width: 6),
                      Text(
                        'Cosmos 3D',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: gt.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _showSheet(context, const SettingsSheet()),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: gt.glassWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: gt.glassBorder, width: 1.0),
                  ),
                  child: Icon(LucideIcons.settings,
                      size: 18, color: gt.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPageIndicator(
      WeatherProvider provider, ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(provider.locationCount, (i) {
          final isSelected = i == provider.selectedLocationIndex;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: isSelected ? 20 : 7,
            height: 7,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: isSelected ? theme.primary : gt.textMuted.withAlpha(100),
            ),
          );
        }),
      ),
    );
  }

  void _showSheet(BuildContext context, Widget sheet) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => sheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    );
  }
}

class _CityWeatherPage extends StatelessWidget {
  final int index;

  const _CityWeatherPage({required this.index});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final ts = context.watch<ThemeSettings>();
    final theme = ts.colors;
    final gt = ts.isDark ? GlassTheme.dark : GlassTheme.light;
    final loc = index < provider.savedLocations.length
        ? provider.savedLocations[index]
        : null;
    final weather = provider.weatherAt(index);

    // Detail cards consume selected-city state; never mount them for a
    // neighbouring page with a different city's heading.
    if (index != provider.selectedLocationIndex) {
      return Center(
          child: Text(loc?.name ?? 'Loading…',
              style: TextStyle(color: gt.textPrimary)));
    }

    if (weather == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              strokeWidth: 2,
              color: gt.textPrimary,
            ),
            const SizedBox(height: 12),
            Text(
              loc?.name ?? 'Loading...',
              style: TextStyle(fontSize: 13, color: gt.textMuted),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: theme.primary,
      backgroundColor: theme.backgroundCard,
      onRefresh: () async {
        await provider.refreshWeather(force: true);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth =
              constraints.maxWidth > 520 ? 520.0 : constraints.maxWidth;

          return Center(
            child: SizedBox(
              width: maxWidth,
              child: _ForecastList(
                children: [
                  _buildCityHeader(context, provider, loc!, theme, gt),
                  if (provider.forecastUpdatedAt case final updatedAt?)
                    Text(
                      provider.errorMessage != null
                          ? 'Could not refresh · showing saved forecast'
                          : 'Updated ${MaterialLocalizations.of(context).formatShortDate(updatedAt.toLocal())}'
                              ' · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(updatedAt.toLocal()), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}',
                      style: TextStyle(color: gt.textSecondary, fontSize: 12),
                    ),
                  WeatherWarningsBar(
                    weather: weather,
                    alerts: provider.alertsAt(index),
                  ),
                  const CurrentWeatherCard(),
                  const HourlyForecastRow(),
                  const PrecipitationChart(),
                  const DailyForecastTile(),
                  const TemperatureGraph(),
                  const WindCompass(),
                  const WeatherDetailGrid(),
                  const UvIndexCard(),
                  const WeatherImpactCard(),
                  const AirQualityCard(),
                  const SunriseSunsetCard(),
                  const MoonPhaseCard(),
                  _buildFooter(context, provider, theme, gt),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCityHeader(
    BuildContext context,
    WeatherProvider provider,
    LocationData loc,
    ZenithThemeColors theme,
    GlassTheme gt,
  ) {
    final weather = provider.weatherAt(index);
    final isDay = weather?.isDay ?? true;
    final code = weather?.weatherCode ?? 0;

    // Clear daytime skies use white type to keep the header integrated with
    // the sky. Rain and storm scenes remain white, while gray daytime scenes
    // keep a darker type treatment for contrast.
    final bool isDarkBackground;
    if (!isDay) {
      isDarkBackground = true;
    } else if (code == 0) {
      isDarkBackground = true;
    } else {
      isDarkBackground = code >= 95 || // storm
          (code >= 51 && code <= 67) ||
          (code >= 80 && code <= 82); // rain
    }
    final titleColor = isDarkBackground ? Colors.white : Colors.black;
    final subtitleColor =
        isDarkBackground ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);

    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 300),
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: titleColor,
              letterSpacing: -0.6,
            ),
            child: Text(loc.name),
          ),
          if (loc.country != null && loc.country!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                style: TextStyle(
                  fontSize: 14,
                  color: subtitleColor,
                  fontWeight: FontWeight.w700,
                ),
                child: Text(loc.country!),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    WeatherProvider provider,
    ZenithThemeColors theme,
    GlassTheme gt,
  ) {
    final localNow = provider.weatherAt(index)?.localTime;
    final timeLabel = localNow != null
        ? '${localNow.hour.toString().padLeft(2, '0')}:${localNow.minute.toString().padLeft(2, '0')}'
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Center(
        child: Column(
          children: [
            Text(
              'Weather',
              style: TextStyle(
                fontSize: 11,
                color: theme.secondary.withAlpha(180),
                letterSpacing: 1.2,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Data by Open-Meteo · Built with Colibry',
              style: TextStyle(
                fontSize: 11,
                color: gt.textMuted.withAlpha(150),
              ),
            ),
            if (timeLabel != null) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.clock,
                      size: 11, color: gt.textMuted.withAlpha(150)),
                  const SizedBox(width: 4),
                  Text(
                    'Local time $timeLabel',
                    style: TextStyle(
                      fontSize: 11,
                      color: gt.textMuted.withAlpha(150),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ForecastList extends StatelessWidget {
  final List<Widget> children;

  const _ForecastList({required this.children});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      itemCount: children.length,
      itemBuilder: (context, index) => children[index],
      separatorBuilder: (_, __) => const SizedBox(height: 16),
    );
  }
}
