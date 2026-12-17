# Colibry Weather → Wear OS port plan

This document describes a battery-conscious Wear OS companion for Colibry Weather. The phone app remains the primary location, forecast, and weather-data owner; the watch presents a small, glanceable subset of the latest saved data.

## Product goals

- Show the selected city, current temperature, condition, and freshness at a glance.
- Provide a six-hour compact forecast and essential sun/moon information without opening the phone app.
- Allow the user to change the watch city and open the matching city in the phone app.
- Work offline from the latest synchronized snapshot.
- Avoid continuous GPS, continuous network polling, animations, or background rendering.
- Match Zenith’s glass, dynamic-color, Nothing-inspired visual language while respecting Wear OS typography and touch targets.

## Recommended Wear OS surfaces

### 1. Tile — primary surface

Build a `WeatherTileService` for the main weather view.

Suggested layout:

- Top: city name and a small “updated” label.
- Main row: weather icon and large current temperature.
- Forecast row: the next 3–4 hours with time and temperature.
- Bottom: refresh/open-phone action and optional precipitation summary.

The Tile should render from the last local snapshot and request a refresh only when the user opens it or taps refresh. Use a short loading state, then keep the previous data visible while new data is requested.

### 2. Complications — secondary surface

Provide several complication families rather than one overloaded complication:

- Short text: `17° · Partly cloudy`.
- Ranged value: current temperature with daily low/high.
- Long text: city, condition, and update age.
- Small image: current weather icon or moon phase.
- Monochromatic image: a simplified weather glyph for ambient mode.

Complications must remain useful when stale. Include a compact stale marker or update age instead of hiding the last known value.

### 3. Wear app — configuration and details

The app should contain:

- City selection from synchronized phone locations.
- Temperature and wind-unit selection.
- A refresh button with last-update time.
- A detailed forecast screen with six hours and the next sunrise/sunset.
- A “Open on phone” action for maps, warnings, and full weather details.

### 4. Optional watch face integration

Do this after the Tile and complications. A watch face should not be required for the first release. If added, use a complication slot and a static weather glyph rather than embedding a constantly animated weather scene.

## Data contract

Create a shared, versioned snapshot model that can be serialized by the phone and read by Wear OS:

```text
schemaVersion
locationId
cityName
countryName
latitude
longitude
temperature
feelsLike
conditionCode
conditionText
isDay
temperatureUnit
windSpeed
windUnit
humidity
precipitationProbability
sunriseEpochSeconds
sunsetEpochSeconds
moonPhase
moonIllumination
retrievedAtEpochSeconds
forecastHours[]
  timeEpochSeconds
  temperature
  conditionCode
  precipitationProbability
```

Rules:

- Store timestamps as UTC epoch seconds and convert only at the presentation boundary.
- Keep the snapshot small; do not send raw API responses, map data, or large image assets.
- Treat missing optional fields as unavailable rather than zero.
- Include `retrievedAtEpochSeconds` so every surface can explain stale data.
- Increment `schemaVersion` whenever fields change and keep a migration path for one previous version.

## Phone ↔ watch synchronization

Use the Wear OS Data Layer API for the companion connection:

- Data item path: `/zenith/weather/snapshot/{locationId}`.
- Data item path: `/zenith/weather/settings`.
- Message path: `/zenith/weather/request-refresh`.
- Message path: `/zenith/weather/open-phone`.

The phone should publish only the selected city snapshot by default. The watch can request another city after the user changes the city in the watch app. Do not send every saved city unless the user explicitly enables multi-city watch access.

Recommended synchronization behavior:

1. Phone receives or loads a fresh snapshot.
2. Phone writes the compact snapshot to its local cache and publishes it to the watch.
3. Watch stores the last received snapshot in a small local data store.
4. Tile and complications read local data immediately.
5. A user-triggered refresh sends a message to the phone.
6. The phone fetches according to the app’s configured refresh policy, then republishes the result.

The watch should never start location tracking simply because a Tile or complication is displayed.

## Local storage

Phone:

- Keep the existing SQLite weather cache as the source of truth.
- Add a compact serialization layer instead of exposing SQLite directly to Wear OS.
- Publish only normalized fields needed by the watch.

Watch:

- Use `DataStore` or a small Room database for the latest snapshot and preferences.
- Retain the last successful snapshot until it is replaced.
- Keep no more than a small bounded history, such as the last two snapshots per city.

## Battery and performance requirements

- No continuous weather animation on the watch.
- No periodic watch network request shorter than the platform’s allowed background budget.
- No GPS request for Tile rendering or complication updates.
- Use immutable/static icons and monochrome assets where possible.
- Update complications only when the snapshot actually changes.
- Coalesce multiple refresh requests into one phone request.
- Keep Tile transitions short and avoid blur/shader-heavy effects.
- Render the weather icon once per state and cache it.
- Show cached content before doing any asynchronous work.
- Add telemetry-free timing logs in debug builds for sync, render, and stale-data paths.

Suggested freshness policy:

- Fresh: less than the phone-selected refresh interval plus a grace period.
- Aging: show the data but display update age.
- Stale: show the data with a stale marker and allow manual refresh.
- Unavailable: show the last location and a clear “Open phone to refresh” action.

## Visual specifications

- Support round and rectangular watch screens.
- Use responsive layouts; never assume one screen diameter.
- Minimum interactive target: 48dp.
- Keep primary temperature at least 24sp in the main Tile state.
- Use a single accent color per surface and maintain contrast in day/night modes.
- Use a translucent card only where the platform compositor can handle it efficiently; prefer a solid tinted surface in ambient mode.
- Use a simplified moon/weather glyph for ambient mode instead of the phone’s 3D scene.
- Keep the city name to one line and ellipsize it.
- Use the watch’s locale and 12/24-hour preference for time formatting.

## Module and package structure

Recommended future structure:

```text
wear/
  src/main/java/com/zenith/weather/wear/
    data/
      WearWeatherSnapshot.kt
      SnapshotSerializer.kt
      WearSnapshotStore.kt
    sync/
      PhoneDataLayerService.kt
      WatchDataLayerClient.kt
    tile/
      WeatherTileService.kt
    complications/
      CurrentWeatherComplicationService.kt
      TemperatureRangeComplicationService.kt
      WeatherIconComplicationService.kt
    ui/
      WearWeatherActivity.kt
      CityPickerActivity.kt
```

Keep the Wear module independent from Flutter UI code. Share only the serialized data contract and constants with the phone module where practical.

## Delivery phases

### Phase 0 — preparation

- Confirm the supported Wear OS API range and target watch devices.
- Add the Wear module and signing/build configuration.
- Define the snapshot schema and serialization tests.
- Add a phone-side Data Layer publisher behind a feature flag.

### Phase 1 — offline watch foundation

- Implement local snapshot storage.
- Build the Wear app’s loading, fresh, aging, stale, and unavailable states.
- Add city selection from synchronized locations.
- Add unit tests for time zones, units, stale data, and missing fields.

### Phase 2 — Tile

- Implement the main weather Tile.
- Add phone refresh messaging.
- Add static preview/sample data for the Tile picker.
- Test round and rectangular devices plus ambient mode.

### Phase 3 — complications

- Implement current temperature, range, long text, and icon complications.
- Update only on meaningful snapshot changes.
- Test lock-screen/ambient readability and stale-data behavior.

### Phase 4 — polish and release

- Add accessibility labels and TalkBack order.
- Profile render and sync costs on a low-end Wear OS device.
- Verify no unexpected location or network work occurs while idle.
- Add screenshots, Play listing assets, and a migration note for existing phone users.

## Acceptance criteria

- A watch with no network still shows the last valid snapshot and its update age.
- Opening the Tile never requires a GPS fix.
- A manual refresh cannot create overlapping phone requests.
- All complication families render with valid placeholder data in the picker.
- The same city, units, and time zone are used on phone and watch.
- The watch surface remains readable in daylight and ambient mode.
- Snapshot/schema migrations are tested before changing the published contract.
- Battery profiling shows no recurring high-frequency work while the Tile and complications are idle.
