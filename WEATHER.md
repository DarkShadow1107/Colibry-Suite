# Colibry Weather

A premium Flutter weather app with animated backgrounds, immersive scene-driven visuals, and a glassmorphism design language. Built on the **Open-Meteo** free API (no API key required).

**Package name:** `zenith_weather`  
**Tested toolchain:** Flutter 3.38.5 / Dart 3.10.4  
**Version:** 0.95.0+95  

---

## Architecture

```
lib/
  main.dart                              Entry point, MultiProvider setup
  models/
    weather_data.dart                    Current weather from Open-Meteo
    forecast_data.dart                   Hourly + daily forecast models
    location_data.dart                   City/location model (serializable)
    weather_alert.dart                   API-sourced weather warnings (25+ fields)
    weather_warning.dart                 Client-side derived warnings from thresholds
  providers/
    weather_provider.dart                Central state (multi-city cache, units, AQI)
    theme_settings.dart                  Theme selection, brightness, wiper config
  services/
    weather_api_service.dart             HTTP client (4 Open-Meteo endpoints)
    weather_cache.dart                   In-memory TTL cache (forecast 10m, AQI 10m, geocoding 30m, warnings 15m)
    location_service.dart                Device geolocation + reverse geocoding
    settings_service.dart                SharedPreferences persistence layer
  ui/
    theme/
      colors.dart                        GlassColors (dark), GlassColorsLight, GlassTheme (dark/light)
      app_theme.dart                     Base ThemeData (Material3, Outfit font)
      text_styles.dart                   8 text style factories (Outfit)
    screens/
      home_screen.dart                   Main screen: PageView per-city, pull-to-refresh
      settings_sheet.dart                Full settings bottom sheet (980 lines)
      privacy_policy_screen.dart         Legal: privacy policy
      terms_of_use_screen.dart           Legal: terms of use
      contact_screen.dart                Legal: contact info
    widgets/
      animated_gradient_bg.dart          Multi-layer background (1051 lines)
      weather_animations.dart            Particle engine (1256 lines)
      glass_container.dart               Reusable BackdropFilter glass card
      current_weather_card.dart          Current conditions display
      city_selector.dart                 Horizontal city pill row
      hourly_forecast_row.dart           Scrollable hourly chips
      hourly_detail_sheet.dart           Hourly detail bottom sheet
      daily_forecast_tile.dart           7-day forecast list
      daily_detail_sheet.dart            Daily detail bottom sheet
      weather_detail_grid.dart           3x3 detail metrics grid
      air_quality_card.dart              European AQI display
      sunrise_sunset_card.dart           Sunrise/sunset + golden hour
      precipitation_chart.dart           24h precipitation chart (custom paint)
      wind_compass.dart                  Compass + Beaufort scale (custom paint)
      temperature_graph.dart             7-day temp graph (custom paint)
      uv_index_card.dart                 UV gauge + recommendation
      weather_impact_card.dart           Contextual tips based on conditions
      weather_warnings_bar.dart          Combined API + derived warning tiles
      weather_warning_sheet.dart         Warning detail bottom sheet
      weather_map_sheet.dart             flutter_map (OpenStreetMap tiles)
      location_search_sheet.dart         City search via Open-Meteo geocoding
      theme_selector_sheet.dart          5-theme grid picker
      weather_3d_view.dart               Interactive 3D weather diorama viewer (GLB assets)
      planet_weather_sheet.dart          Astronomical 3D Solar System & Planetary Weather Explorer
```

**Total: 41 Dart files** (1 entry + 5 models + 2 providers + 4 services + 3 theme + 5 screens + 21 widgets).

---

## Dependencies

| Package | Purpose |
|---------|---------|
| `provider` | State management |
| `google_fonts` | Outfit font family |
| `flutter_animate` | Transition animations |
| `lucide_icons` | Icon set (exclusively) |
| `shared_preferences` | Local persistence |
| `http` | API requests |
| `intl` | Date/time formatting |
| `geolocator` | Device GPS |
| `geocoding` | Reverse geocoding |
| `flutter_map` + `latlong2` | Map tiles |

---

## API

All data comes from **Open-Meteo** (free, no API key, no tracking):

| Endpoint | Purpose | TTL |
|----------|---------|-----|
| `/v1/forecast` | Current + hourly + daily weather (7-day) | 10 min |
| `/v1/air-quality` | European AQI + PM2.5/PM10/CO/NO2/SO2/O3 | 10 min |
| `/v1/weather-warnings` | Official weather alerts by country | 15 min |
| `geocoding-api.open-meteo.com/v1/search` | City name search | 30 min |

All timeouts: 10-15s. Errors wrapped in `ApiException`. Responses cached in `WeatherCache` (in-memory, auto-expiring by lat/lon key).

---

## Theme System

### 5 Built-in Themes

Each theme has dark and light variants, selected via `ThemeSettings`.

| Theme | Background | Primary | Secondary | Tertiary |
|-------|-----------|---------|-----------|----------|
| **Midnight Aurora** | `#0F071D` | `#8A2BE2` | `#00FFE0` | `#FF2E93` |
| **Emerald Abyss** | `#041812` | `#00A86B` | `#00FF88` | `#80FF00` |
| **Solar Flare** | `#1B0700` | `#D43F00` | `#FFA500` | `#FFCC00` |
| **Cyberpunk Neon** | `#120216` | `#FF007F` | `#00FFE0` | `#FFFF00` |
| **Nothing** | `#000000` | `#FF0000` | `#FFFFFF` | `#666666` |

### Brightness Modes
- **Dark** -- default, full dark palette
- **Light** -- warm whites, muted accents
- **System** -- follows `PlatformDispatcher.platformBrightness`

### Glass Colors
`GlassTheme` provides instance-level theme-aware colors for glassmorphism effects:
```dart
final gt = ts.isDark ? GlassTheme.dark : GlassTheme.light;
// gt.glassWhite, gt.glassBorder, gt.textPrimary, gt.textSecondary, gt.textMuted
```

All UI cards use `GlassContainer` with `BackdropFilter` blur (sigma 20), translucent backgrounds, and subtle borders.

---

## Visual System (The Big Three)

### 1. Animated Gradient Background (`animated_gradient_bg.dart`, 1051 lines)

A 4-layer Stack composition:
1. **`_ScenePainter`** -- CustomPaint with animated gradient blobs, sky gradients, sun/moon, stars, cloud layers, rain/snow accumulation, fog banks, dynamic blobs, vignette
2. **`WeatherAnimations`** -- Particle overlay (when not reduce-motion)
3. **`widget.child`** -- The actual UI content
4. **`_WaterDropletOverlay`** -- Rain/snow glass droplets (when rainy/snowy, not reduce-motion)

Three animation controllers drive the background:
- **Blob controller** (25s loop) -- 2-3 radial gradient blobs orbit slowly
- **Scene controller** (60s loop) -- Drives cloud drift, fog movement, star twinkle
- **Droplet controller** (8s loop) -- Drives water droplet lifecycle

### 2. Weather Particle Engine (`weather_animations.dart`, 1256 lines)

10 animation controllers drive a `CustomPaint` layer. Scene is determined from WMO weather code + isDay flag.

#### Scene Types

| Scene | WMO Codes | Key Effects |
|-------|-----------|-------------|
| **sunny** | 0, isDay=true | Sun glow (3-layer radial), 35 dust motes, warm blobs |
| **stars** | 0, isDay=false | 200 twinkling stars (color variants: blue/yellow/white), moon glow, deep-blue blobs |
| **cloudy** | 1-3 | 6 drifting multi-puff cloud shapes, gray blobs |
| **overcast** | 3 | Denser clouds, darker blobs |
| **rain** | 51-67, 80-82 | 280 raindrops (wind + turbulence), rain curtain, 20 splashes, 8 puddles with ripples, ground marks |
| **storm** | >=95 | Heavy rain, 5 lightning bolts (branching + screen flash), dark clouds |
| **snow** | 71-77, 85-86 | 180 snowflakes (simple + crystal with rotation), snow accumulation layer |
| **fog** | 45-48 | Fog bank layers, 30 fog wisps (slow-drifting translucent ovals) |

#### Conditional Effects
- **Heat shimmer** (sunny + temp >32C): sinusoidal distortion lines at bottom
- **Wind lines** (wind >20 km/h): 25 horizontal streak particles
- **Ground marks**: Raindrops create expanding blue ovals at impact points (max 60, fade over 0.6s)

#### Particle Counts
| Particle | Count | Behavior |
|----------|-------|----------|
| Rain drops | 280 | Foreground + background layers, wind angle, turbulence |
| Snow flakes | 180 | Drift, rotation, crystal branches for larger flakes |
| Clouds | 6 | Multi-puff shapes, slow horizontal drift |
| Fog wisps | 30 | Stretched ovals, very slow drift |
| Lightning | 5 max | Branching bolts, screen flash, cloud illumination |
| Dust motes | 35 | Floating particles (sunny days only) |
| Wind streaks | 25 | Horizontal lines (windy conditions) |
| Puddles | 8 | Bottom of screen, expanding ripple rings |
| Stars | 200 | 3 color variants (7% blue, 9% yellow, 84% white), twinkle at varying speeds |

### 3. Water Droplet Overlay (`_WaterDropletOverlay` in `animated_gradient_bg.dart`)

- **80 droplets** with random positions, sizes (2-9px radius), alpha (0.15-0.70)
- Each droplet renders 5 layers: body (blue circle), rim (white stroke), primary highlight, secondary highlight, drop shadow
- Droplets wobble (sine-based x offset) and drift downward slowly
- Fade in/out lifecycle over 8s animation cycle
- Only active during rain/snow scenes, disabled with reduce-motion

---

## Wiper System

A realistic car-windshield wiper simulation. Active when:
- `enable3d` is true AND
- `showWiper` is true AND
- Weather is rainy OR snowy AND
- `wiperFreq` is not `off`

### Configuration

| Setting | Type | Values | Persisted |
|---------|------|--------|-----------|
| `showWiper` | `bool` | true/false | `zenith_show_wiper` |
| `wiperSpeed` | `WiperSpeed` | slow (0.6x), normal (1.0x), fast (1.6x) | Yes |
| `wiperFreq` | `WiperFrequency` | off, intermittent, continuous1/2/3 | Yes |

### Wiper Geometry (`_WiperDef`)

| Property | Value | Description |
|----------|-------|-------------|
| Pivot | (50%, 2.5%) | Top-center (phone notch position) |
| Arm length | 33% of screen height | |
| Blade length | 13.2% of screen height | |
| Total reach | ~46% of screen height | |
| Sweep range | 30deg to 150deg | 120deg total arc |
| Angle function | `-cos(t * pi)` | Smooth back-and-forth sweep |

### Rendering

The wiper is drawn **last** in `paint()` (highest z-index within the weather canvas):

1. **`_drawWiperClear()`** -- Swept arc path filled with `SweepGradient` (white-to-transparent) showing the cleared zone + thin water-streak line along blade
2. **`_drawWipers()`** -- Full mechanical rendering: pivot notch (radial gradient + rim + lens highlight), arm shadow + body + highlight, joint circle with metallic rim, blade holder + rubber blade + highlight, water line along blade edge, 5 trailing water droplets
3. **`_isInWiperPath()`** -- Point-in-arc collision test: rain drops inside the swept area are skipped, creating the "wiping" effect

### Frequency Behavior
- **off**: Wiper parked at 25% angle (mid-sweep), no animation
- **intermittent**: Active for 35% of cycle, parked at 25% angle for 65%
- **continuous1/2/3**: Continuous sweeping at speed modifier

---

## Weather Data

### Current Weather (`WeatherData`)
Temperature, feels-like, humidity, wind (speed + direction + gusts), pressure, UV, visibility, weather code (WMO 0-99), precipitation, cloud cover, dew point, isDay flag.

### Forecasts
- **Hourly** (`HourlyForecast`): temp, precip probability, weather code, humidity, wind, UV per hour
- **Daily** (`DailyForecast`): high/low, precip sum, sunrise/sunset, UV max, wind max per day

### Air Quality
European AQI scale (Good/Fair/Moderate/Poor/Very Poor) + PM2.5, PM10, CO, NO2, SO2, O3.

### Warnings (Dual Source)

**API-sourced** (`WeatherAlert`): Parsed from Open-Meteo weather-warnings endpoint. 25+ fields including event, awareness type/level, severity, urgency, polygon, coordinates. 20+ alert types mapped to icons (wind, rain, thunderstorm, fog, snow, heat, cold, UV, coastal, etc.).

**Client-derived** (`WeatherWarning` + `deriveWarnings()`): Generated locally from `WeatherData` thresholds:
- Thunderstorm (code >= 95)
- Heat (>30/35C), Cold (<0/-5C)
- Heavy rain (>5/10mm), High wind (>40/60 km/h)
- Fog (codes 45-48), High UV (>7/>10)
- High humidity, Low visibility, Snow, Low pressure (<1000 hPa)

Each warning has severity: advisory < watch < warning < severe.

---

## Multi-City Support

- Saved locations stored as JSON in SharedPreferences
- `WeatherProvider` maintains a `_CityCache` per location index (weather, hourly, daily, alerts, AQI)
- `PageView.builder` in `HomeScreen` swipes between cities
- City selector pills shown when >1 city saved
- Pull-to-refresh per city page
- Add/remove cities via settings sheet (inline geocoding search)

---

## Settings

### Units
- Temperature: Celsius / Fahrenheit
- Wind speed: km/h / mph
- Pressure: hPa / inHg

### Appearance
- Reduce Motion (disables all particle animations + droplet overlay)
- Brightness: Dark / Light / System
- 3D Mode (enables wiper system)
- Wiper: toggle, speed (slow/normal/fast), frequency (off/intermittent/continuous1-3)

### Locations
- List of saved cities with delete
- Add location via inline search (Open-Meteo geocoding)

### Theme
- 2-column grid of 5 theme cards with color previews

### Legal
- Privacy Policy, Terms of Use, Contact (zenith.weather.app@gmail.com)

---

## Key Implementation Details

### Rendering Order (paint() method)
1. Fog base (if fog scene)
2. Sun glow / stars
3. Dust motes (sunny days)
4. Clouds
5. Rain/snow/puddles/marks
6. Lightning (storms)
7. Fog wisps
8. Wind lines / heat shimmer
9. **Wiper clear + wiper arm** (last = highest z-index)

### Performance Considerations & Power Optimization
- **Smart Ticker Controllers**: `WeatherAnimations` selectively runs only active animation controllers based on current weather conditions (e.g. rain, snow, storm, fog, wind, shimmer, wiper). Inactive controllers are stopped to save battery and CPU cycles.
- **Lifecycle Pausing**: Both `AnimatedGradientBg` and `WeatherAnimations` implement `WidgetsBindingObserver` to completely pause all animation controllers when the app enters `paused` or `inactive` states.
- **Parallel Fetching**: `WeatherProvider` fetches the primary active city first for instant UI presentation, and fetches multi-city data & API endpoints (`weather`, `air-quality`, `weather-warnings`) concurrently using `Future.wait()`.
- **Droplet Overlay Management**: Water droplets only animate when rain or snow scenes are active and reduce motion is disabled.
- **3D Power Controls**: Auto-rotation in 3D viewers can be paused individually or via the Reduce Motion toggle.

### 3D GLB Models & Space Explorer
- **Interactive 3D Diorama (`weather_3d_view.dart`)**: Dynamic condition-driven 3D GLB renderer displaying interactive models for Sun, Moon, Cloud, Lightning, Snowy Mountain, Sun Umbrella, Rain Umbrella, Linden Tree, Grass Field, and Sand Dunes.
- **Astronomical 3D Planetary Explorer (`planet_weather_sheet.dart`)**: Interplanetary weather card with 3D models for all 9 planets (Mercury, Venus, Earth, Mars, Jupiter, Saturn, Uranus, Neptune, Pluto), featuring extreme weather facts, pressure, temperature ranges, and atmospheric compositions.

### Persistence (SharedPreferences keys)
- `zenith_theme_index` -- selected theme
- `zenith_brightness_mode` -- dark/light/system
- `zenith_reduce_motion` -- reduce motion toggle
- `zenith_3d_mode` -- 3D/wiper mode toggle
- `zenith_show_wiper` -- wiper visibility
- `zenith_wiper_speed` -- slow/normal/fast
- `zenith_wiper_freq` -- off/intermittent/continuous1-3
- `zenith_saved_locations` -- JSON array of city objects
- `zenith_selected_location` -- index of selected city
- `zenith_temp_unit`, `zenith_wind_unit`, `zenith_pressure_unit` -- unit preferences

---

## Known Limitations / Deferred Work

1. **zenith_ui migration** -- Weather app has its own local copies of `GlassColors`, `GlassContainer`, `AnimatedGradientBg`, etc. The shared `zenith_ui` package exists but is not yet consumed.
2. **No pinch-to-zoom on map** -- Basic flutter_map with zoom buttons only.
3. **No offline caching** -- All data requires network (except SharedPreferences settings).
4. **Weather data accuracy** -- Open-Meteo is free and generally reliable but may have gaps for some regions.

---

## Building

```powershell
# Single app
cd "Colibry Weather"
flutter build apk --release --split-per-abi

# All apps
.\build_all.ps1    # Interactive menu
.\collect_arm64.ps1 # Collect arm64 APKs to dist/
```
