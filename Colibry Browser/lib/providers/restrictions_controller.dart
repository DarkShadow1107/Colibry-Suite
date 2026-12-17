import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/restriction.dart';
import '../services/storage_service.dart';

class RestrictionsController extends ChangeNotifier {
  RestrictionsController(this._storage);
  final StorageService _storage;
  final _uuid = const Uuid();

  RestrictionState get state => _storage.restrictions;

  bool get isActive => state.enabled;

  // --- Allow/block decision ---
  RestrictionDecision? evaluate(String url) {
    if (!state.enabled) return null;
    final host = _host(url);
    if (host == null) return null;
    for (final r in state.rules) {
      if (!r.enabled) continue;
      if (r.type == RestrictionType.blockList &&
          _hostMatches(host, r.value)) {
        return RestrictionDecision.block;
      }
      if (r.type == RestrictionType.keyword &&
          url.toLowerCase().contains(r.value.toLowerCase())) {
        return RestrictionDecision.block;
      }
    }
    final allowRules = state.rules
        .where((r) => r.enabled && r.type == RestrictionType.allowList)
        .toList();
    if (allowRules.isNotEmpty) {
      final allowed = allowRules.any((r) => _hostMatches(host, r.value));
      if (!allowed) return RestrictionDecision.block;
    }
    return null;
  }

  String? _host(String url) {
    try {
      return Uri.parse(url).host.toLowerCase();
    } catch (_) {
      return null;
    }
  }

  bool _hostMatches(String host, String pattern) {
    final p = pattern.trim().toLowerCase();
    if (p.isEmpty) return false;
    if (p == host) return true;
    if (host.endsWith('.$p')) return true;
    return false;
  }

  // --- Time limit ---
  bool isOverDailyLimit() {
    if (state.dailyMinutesLimit <= 0) return false;
    _maybeResetUsage();
    return state.minutesUsedToday >= state.dailyMinutesLimit;
  }

  void _maybeResetUsage() {
    final resetAt = state.usageResetAt;
    if (resetAt == null || DateTime.now().isAfter(resetAt)) {
      _setState(state.copyWith(
        minutesUsedToday: 0,
        usageResetAt: _nextMidnight(),
      ));
    }
  }

  DateTime _nextMidnight() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1);
  }

  Future<void> addMinutes(int minutes) async {
    _maybeResetUsage();
    final updated = state.minutesUsedToday + minutes;
    await _setState(state.copyWith(minutesUsedToday: updated));
  }

  // --- PIN ---
  static String hashPin(String pin) {
    final bytes = utf8.encode(pin);
    return sha256.convert(bytes).toString();
  }

  bool verifyPin(String pin) {
    if (state.pinHash == null) return true;
    return hashPin(pin) == state.pinHash;
  }

  Future<void> setPin(String pin) async {
    await _setState(state.copyWith(pinHash: hashPin(pin)));
  }

  Future<void> clearPin() async {
    await _setState(state.copyWith(pinHash: null));
  }

  // --- Rules ---
  Future<void> addRule(Restriction r) async {
    final list = [...state.rules, r];
    await _setState(state.copyWith(rules: list));
  }

  Future<void> updateRule(Restriction r) async {
    final list = state.rules.map((e) => e.id == r.id ? r : e).toList();
    await _setState(state.copyWith(rules: list));
  }

  Future<void> removeRule(String id) async {
    final list = state.rules.where((e) => e.id != id).toList();
    await _setState(state.copyWith(rules: list));
  }

  // --- Toggles ---
  Future<void> setEnabled(bool v) async {
    await _setState(state.copyWith(enabled: v));
  }

  Future<void> setForceSafeSearch(bool v) async {
    await _setState(state.copyWith(forceSafeSearch: v));
  }

  Future<void> setLockIncognito(bool v) async {
    await _setState(state.copyWith(lockIncognito: v));
  }

  Future<void> setRequirePinToExit(bool v) async {
    await _setState(state.copyWith(requirePinToExit: v));
  }

  Future<void> setDailyMinutesLimit(int minutes) async {
    await _setState(state.copyWith(
      dailyMinutesLimit: minutes,
      minutesUsedToday: 0,
      usageResetAt: _nextMidnight(),
    ));
  }

  String newId() => _uuid.v4();

  Future<void> _setState(RestrictionState s) async {
    await _storage.setRestrictions(s);
    notifyListeners();
  }
}

enum RestrictionDecision { allow, block }
