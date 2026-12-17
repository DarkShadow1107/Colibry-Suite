import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter/widgets.dart' show Locale;
import '../models/location_data.dart';

class LocationService {
  final Geocoding _geocoding = Geocoding(locale: const Locale('en'));

  Future<LocationData> getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw LocationException(
          'Location services are disabled. Please enable them in settings.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw LocationException('Location permission denied.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw LocationException(
          'Location permission permanently denied. Please enable in app settings.');
    }

    // Reuse a recent system fix when available. This avoids waiting for a
    // fresh GPS lock on every first launch while still falling back to a
    // current medium-accuracy fix when no usable position exists.
    final lastKnown = await Geolocator.getLastKnownPosition();
    final position = lastKnown != null && lastKnown.accuracy <= 1000
        ? lastKnown
        : await Geolocator.getCurrentPosition(
            // Weather requests do not need turn-by-turn precision. Medium
            // accuracy returns faster and uses considerably less battery than
            // a high-accuracy GPS fix.
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 6),
            ),
          );

    String cityName = 'Unknown';
    try {
      final placemarks = await _geocoding
          .placemarkFromCoordinates(
            position.latitude,
            position.longitude,
          )
          .timeout(const Duration(seconds: 2));
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        cityName = p.locality ??
            p.subAdministrativeArea ??
            p.administrativeArea ??
            'Unknown';
      }
    } catch (_) {}

    return LocationData(
      name: cityName,
      country: null,
      admin1: null,
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }
}

class LocationException implements Exception {
  final String message;
  LocationException(this.message);

  @override
  String toString() => message;
}
