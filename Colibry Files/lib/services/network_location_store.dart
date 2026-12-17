import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/network_location.dart';

class NetworkLocationStore {
  static const _profilesKey = 'zenith_files_network_locations_v1';
  static const _passwordPrefix = 'zenith_files_network_password_';

  final FlutterSecureStorage _secureStorage;

  NetworkLocationStore({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  Future<List<NetworkLocation>> loadLocations() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_profilesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(NetworkLocation.fromJson)
          .whereType<NetworkLocation>()
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveLocations(List<NetworkLocation> locations) async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = jsonEncode(
      locations.map((location) => location.toJson()).toList(),
    );
    await preferences.setString(_profilesKey, encoded);
  }

  Future<String?> readPassword(String id) =>
      _secureStorage.read(key: '$_passwordPrefix$id');

  Future<void> writePassword(String id, String password) async {
    final key = '$_passwordPrefix$id';
    if (password.isEmpty) {
      await _secureStorage.delete(key: key);
    } else {
      await _secureStorage.write(key: key, value: password);
    }
  }

  Future<void> deletePassword(String id) =>
      _secureStorage.delete(key: '$_passwordPrefix$id');
}
