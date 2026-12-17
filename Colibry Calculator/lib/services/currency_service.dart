import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef CurrencyRateSnapshot = ({
  Map<String, double> rates,
  DateTime? checkedAt,
  bool refreshFailed,
});

class CurrencyService {
  static const _endpoint = 'https://open.er-api.com/v6/latest';
  static const Duration _timeout = Duration(seconds: 6);
  static Map<String, double>? _cachedRates;
  static DateTime? _cachedAt;
  static String? _cachedBase;
  static const _cacheTtl = Duration(hours: 6);

  static Future<CurrencyRateSnapshot> fetchRates(
    String base, {
    bool force = false,
    http.Client? client,
  }) async {
    final cached = _cachedBase == base ? _cachedRates : null;
    final checkedAt = _cachedBase == base ? _cachedAt : null;
    if (!force &&
        cached != null &&
        checkedAt != null &&
        DateTime.now().difference(checkedAt) < _cacheTtl) {
      return (rates: cached, checkedAt: checkedAt, refreshFailed: false);
    }
    try {
      final uri = Uri.parse('$_endpoint/${Uri.encodeComponent(base)}');
      final response = await (client == null ? http.get(uri) : client.get(uri))
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final rates = decoded['rates'];
          if (rates is Map) {
            final parsed = <String, double>{};
            for (final entry in rates.entries) {
              final value = entry.value;
              if (entry.key is String &&
                  value is num &&
                  value.isFinite &&
                  value > 0) {
                parsed[entry.key as String] = value.toDouble();
              }
            }
            if (parsed.keys.any((code) => code != base)) {
              parsed[base] = 1.0;
              final rates = Map<String, double>.unmodifiable(parsed);
              final fetchedAt = DateTime.now();
              _cachedRates = rates;
              _cachedBase = base;
              _cachedAt = fetchedAt;
              return (rates: rates, checkedAt: fetchedAt, refreshFailed: false);
            }
          }
        }
      }
    } on TimeoutException {
      debugPrint('Currency API timed out');
    } catch (e) {
      debugPrint('Currency API error: $e');
    }
    return (
      rates: cached ?? _fallback(base),
      checkedAt: checkedAt,
      refreshFailed: true,
    );
  }

  static Map<String, double> _fallback(String base) {
    const staticRates = {
      'EUR': 1.0,
      'USD': 1.08,
      'GBP': 0.85,
      'JPY': 162.0,
      'CHF': 0.96,
      'CAD': 1.48,
      'AUD': 1.66,
      'CNY': 7.83,
      'RON': 4.97,
      'INR': 91.5,
      'BRL': 6.05,
      'MXN': 21.7,
      'KRW': 1495.0,
      'SGD': 1.45,
      'HKD': 8.46,
      'NZD': 1.83,
      'SEK': 11.42,
      'NOK': 11.78,
      'TRY': 35.8,
      'ZAR': 20.6,
    };
    final baseRate = staticRates[base] ?? 1.0;
    return staticRates.map((k, v) => MapEntry(k, v / baseRate));
  }
}
