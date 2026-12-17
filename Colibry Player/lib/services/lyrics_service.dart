import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Result of a lyrics lookup.
class LyricsResult {
  const LyricsResult({this.text, this.error, this.source});
  final String? text;
  final String? error;
  final String? source;

  bool get hasText => text != null && text!.trim().isNotEmpty;
}

/// Fetches lyrics from public APIs. Tries lyrics.ovh first, falls back to
/// a stub message so the UI never crashes if offline.
class LyricsService extends ChangeNotifier {
  LyricsService();

  static const _timeout = Duration(seconds: 6);
  final http.Client _client = http.Client();

  LyricsResult? _current;
  LyricsResult? get current => _current;
  bool _loading = false;
  bool get isLoading => _loading;
  int _requestGeneration = 0;
  String? _currentKey;

  /// Cache key -> LyricsResult. Capped to 64 entries to avoid leaking memory.
  final Map<String, LyricsResult> _cache = <String, LyricsResult>{};
  final Map<String, Future<LyricsResult>> _inflight =
      <String, Future<LyricsResult>>{};

  Future<LyricsResult> fetch(String? artist, String? title) async {
    final cleanArtist = (artist ?? '').trim();
    final cleanTitle = (title ?? '').trim();
    if (cleanArtist.isEmpty && cleanTitle.isEmpty) {
      _requestGeneration++;
      _currentKey = null;
      _current = null;
      _loading = false;
      notifyListeners();
      return const LyricsResult(error: 'No track info available');
    }
    final key = '$cleanArtist|$cleanTitle'.toLowerCase();
    final generation = ++_requestGeneration;
    _currentKey = key;
    final cached = _cache[key];
    if (cached != null) {
      _current = cached;
      _loading = false;
      notifyListeners();
      return cached;
    }
    _current = null;
    _loading = true;
    notifyListeners();
    LyricsResult result;
    final pending = _inflight[key];
    final request = pending ?? _fetchOvh(cleanArtist, cleanTitle);
    if (pending == null) _inflight[key] = request;
    try {
      result = await request;
    } catch (error) {
      result = LyricsResult(
        error: 'Offline — lyrics unavailable',
        source: 'cache',
      );
    } finally {
      if (identical(_inflight[key], request)) _inflight.remove(key);
    }
    if (result.hasText) {
      _cache[key] = result;
      if (_cache.length > 64) {
        _cache.remove(_cache.keys.first);
      }
    }
    if (generation == _requestGeneration && _currentKey == key) {
      _current = result;
      _loading = false;
      notifyListeners();
    }
    return result;
  }

  Future<LyricsResult> _fetchOvh(String artist, String title) async {
    final uri = Uri.parse(
      'https://api.lyrics.ovh/v1/${Uri.encodeComponent(artist)}/${Uri.encodeComponent(title)}',
    );
    final resp = await _client.get(uri).timeout(_timeout);
    if (resp.statusCode != 200) {
      return const LyricsResult(error: 'Lyrics not found');
    }
    final body = json.decode(resp.body) as Map<String, dynamic>;
    final text = body['lyrics'] as String?;
    if (text == null || text.trim().isEmpty) {
      return const LyricsResult(error: 'Lyrics not found');
    }
    return LyricsResult(text: text.trim(), source: 'lyrics.ovh');
  }

  void clear() {
    _requestGeneration++;
    _currentKey = null;
    _loading = false;
    _current = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
