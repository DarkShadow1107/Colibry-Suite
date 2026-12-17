import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/vault_item.dart';
import '../services/vault_crypto_service.dart';
import '../services/vault_storage.dart';

enum VaultState { loading, setup, locked, unlocked }

enum VaultFilter { all, favorites, logins, cards, notes }

class VaultController extends ChangeNotifier with WidgetsBindingObserver {
  static const String _autoLockMinutesKey = 'vault_auto_lock_minutes';
  static const String _biometricKey = 'vault_biometric_preference';
  static const String _privacyModeKey = 'vault_privacy_mode';
  static const _clipboardChannel = MethodChannel('zenith/vault/clipboard');

  final VaultStorage _storage;
  final VaultCryptoService _crypto;

  VaultController({VaultStorage? storage, VaultCryptoService? crypto})
    : _storage = storage ?? VaultStorage(),
      _crypto = crypto ?? VaultCryptoService();

  VaultState _state = VaultState.loading;
  VaultFilter _filter = VaultFilter.all;
  List<VaultItem> _items = <VaultItem>[];
  String _searchQuery = '';
  String? _masterPassword;
  String? _envelope;
  String? _error;
  String? _lastCopiedSecret;
  String? _lastClipboardToken;
  Timer? _clipboardTimer;
  Timer? _backgroundLockTimer;
  Future<void> _clipboardWriteQueue = Future<void>.value();
  int _clipboardGeneration = 0;
  DateTime? _backgroundAt;
  SharedPreferences? _preferences;
  int _autoLockMinutes = 5;
  bool _biometricPreference = false;
  bool _privacyMode = true;
  int _failedUnlockAttempts = 0;
  bool _isSaving = false;
  bool _isDemoVault = false;
  Future<void> _writeQueue = Future<void>.value();
  int _pendingSaves = 0;
  int _itemsVersion = 0;
  int _healthVersion = -1;
  DateTime? _nextHealthChange;
  ({int weak, int old, int reused}) _health = (weak: 0, old: 0, reused: 0);
  int _unlockGeneration = 0;
  bool _disposed = false;
  Future<void>? _initQueue;

  VaultState get state => _state;
  VaultFilter get filter => _filter;
  String get searchQuery => _searchQuery;
  String? get error => _error;
  bool get isLoading => _state == VaultState.loading;
  bool get isSetup => _state == VaultState.setup;
  bool get isLocked => _state == VaultState.locked;
  bool get isUnlocked => _state == VaultState.unlocked;
  bool get isSaving => _isSaving;
  bool get hasVault => _envelope != null;
  bool get isDemoVault => _isDemoVault;
  bool get biometricPreference => _biometricPreference;
  bool get privacyMode => _privacyMode;
  int get autoLockMinutes => _autoLockMinutes;
  int get failedUnlockAttempts => _failedUnlockAttempts;
  bool get hasCopiedSecret => _lastCopiedSecret != null;

  List<VaultItem> get items => List.unmodifiable(_items);

  List<VaultItem> get filteredItems {
    final query = _searchQuery.trim().toLowerCase();
    return _items
        .where((item) {
          final matchesFilter = switch (_filter) {
            VaultFilter.all => true,
            VaultFilter.favorites => item.favorite,
            VaultFilter.logins => item.type == VaultItemType.login,
            VaultFilter.cards => item.type == VaultItemType.card,
            VaultFilter.notes => item.type == VaultItemType.secureNote,
          };
          if (!matchesFilter) return false;
          if (query.isEmpty) return true;
          return item.title.toLowerCase().contains(query) ||
              item.username.toLowerCase().contains(query) ||
              item.website.toLowerCase().contains(query) ||
              item.folder.toLowerCase().contains(query) ||
              item.notes.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  List<VaultItem> get loginItems => _items
      .where((item) => item.type == VaultItemType.login)
      .toList(growable: false);

  ({int weak, int old, int reused}) get passwordHealth {
    if (!isUnlocked) return (weak: 0, old: 0, reused: 0);
    final now = DateTime.now();
    final nextChange = _nextHealthChange;
    if (_healthVersion == _itemsVersion &&
        (nextChange == null || now.isBefore(nextChange))) {
      return _health;
    }
    var weak = 0;
    var old = 0;
    var reused = 0;
    DateTime? nextExpiry;
    final counts = <String, int>{};
    for (final item in _items) {
      if (!item.isLogin) continue;
      if (item.hasWeakPassword) weak++;
      final expires = item.updatedAt.add(const Duration(days: 181));
      if (!now.isBefore(expires)) {
        old++;
      } else if (nextExpiry == null || expires.isBefore(nextExpiry)) {
        nextExpiry = expires;
      }
      if (item.password.isNotEmpty) {
        final count = (counts[item.password] ?? 0) + 1;
        counts[item.password] = count;
        if (count == 2) reused++;
      }
    }
    _nextHealthChange = nextExpiry;
    _healthVersion = _itemsVersion;
    return _health = (weak: weak, old: old, reused: reused);
  }

  int get weakPasswordCount => passwordHealth.weak;
  int get oldPasswordCount => passwordHealth.old;
  int get reusedPasswordCount => passwordHealth.reused;

  int get healthScore {
    final health = passwordHealth;
    final deductions =
        (health.weak * 11) + (health.old * 7) + (health.reused * 9);
    return max(0, 100 - min(78, deductions));
  }

  String get healthLabel {
    if (healthScore >= 90) return 'Excellent';
    if (healthScore >= 70) return 'Good';
    if (healthScore >= 45) return 'Needs attention';
    return 'At risk';
  }

  Future<void> init() {
    final existing = _initQueue;
    if (existing != null) return existing;
    final operation = _initialize();
    _initQueue = operation;
    return operation;
  }

  Future<void> _initialize() async {
    WidgetsBinding.instance.addObserver(this);
    _preferences = await SharedPreferences.getInstance();
    if (_disposed) return;
    _autoLockMinutes = min(
      1440,
      max(1, _preferences?.getInt(_autoLockMinutesKey) ?? 5),
    );
    _biometricPreference = _preferences?.getBool(_biometricKey) ?? false;
    _privacyMode = _preferences?.getBool(_privacyModeKey) ?? true;
    _envelope = await _storage.readEnvelope();
    if (_disposed) return;
    _state = _envelope == null ? VaultState.setup : VaultState.locked;
    _notify();
  }

  Future<bool> createVault({
    required String masterPassword,
    bool includeSampleItems = true,
  }) async {
    if (_disposed || _state != VaultState.setup || _isSaving) return false;
    final generation = ++_unlockGeneration;
    final validation = validateMasterPassword(masterPassword);
    if (validation != null) {
      _error = validation;
      _notify();
      return false;
    }

    _error = null;
    _masterPassword = masterPassword;
    _items = includeSampleItems ? VaultItem.demoItems() : <VaultItem>[];
    _isDemoVault = includeSampleItems;
    final version = ++_itemsVersion;
    final saved = await _saveVault(
      snapshot: _items,
      version: version,
      rollbackItems: const <VaultItem>[],
    );
    if (_disposed) return false;
    if (!saved) {
      _masterPassword = null;
      _items = <VaultItem>[];
      _isDemoVault = false;
      _state = VaultState.setup;
      _notify();
      return false;
    }
    if (generation != _unlockGeneration) {
      _masterPassword = null;
      _items = <VaultItem>[];
      _isDemoVault = false;
      _state = VaultState.locked;
      _notify();
      return false;
    }
    _state = VaultState.unlocked;
    _notify();
    return true;
  }

  Future<bool> unlock(String masterPassword) async {
    if (_disposed || _state != VaultState.locked || _envelope == null) {
      return false;
    }
    final generation = ++_unlockGeneration;
    if (masterPassword.isEmpty) {
      _error = 'Enter your master password to continue.';
      _notify();
      return false;
    }

    try {
      var envelope = _envelope!;
      List<VaultItem> decrypted;
      try {
        decrypted = await _crypto.decrypt(
          envelope: envelope,
          masterPassword: masterPassword,
        );
      } catch (_) {
        if (_disposed || generation != _unlockGeneration) return false;
        final backup = await _storage.readBackupEnvelope();
        if (backup == null || backup.isEmpty || backup == envelope) rethrow;
        decrypted = await _crypto.decrypt(
          envelope: backup,
          masterPassword: masterPassword,
        );
        if (_disposed || generation != _unlockGeneration) return false;
        final recovery = _writeQueue.then((_) async {
          if (_disposed || generation != _unlockGeneration) return;
          await _storage.restoreVerifiedBackup(backup);
        });
        _writeQueue = recovery.catchError((_) {});
        try {
          await recovery;
        } catch (_) {
          if (!_disposed && generation == _unlockGeneration) {
            _error = 'The backup unlocked, but it could not be restored.';
            _notify();
          }
          return false;
        }
        envelope = backup;
      }
      if (_disposed ||
          generation != _unlockGeneration ||
          _state != VaultState.locked) {
        return false;
      }
      _envelope = envelope;
      _masterPassword = masterPassword;
      _items = decrypted;
      _itemsVersion++;
      _isDemoVault = _items.any((item) => item.id.startsWith('demo-'));
      _failedUnlockAttempts = 0;
      _error = null;
      _state = VaultState.unlocked;
      _notify();
      return true;
    } catch (_) {
      if (_disposed || generation != _unlockGeneration) return false;
      _failedUnlockAttempts++;
      _error = 'That password did not unlock this vault.';
      _notify();
      return false;
    }
  }

  void lock() {
    _unlockGeneration++;
    if (!isUnlocked) return;
    _backgroundLockTimer?.cancel();
    _backgroundLockTimer = null;
    unawaited(clearClipboard());
    _itemsVersion++;
    _items = <VaultItem>[];
    _masterPassword = null;
    _searchQuery = '';
    _filter = VaultFilter.all;
    _state = VaultState.locked;
    _isDemoVault = false;
    _notify();
  }

  Future<void> deleteVault() async {
    _unlockGeneration++;
    await clearClipboard();
    final operation = _writeQueue.then((_) async {
      await _storage.deleteVault();
      _envelope = null;
      _itemsVersion++;
      _items = <VaultItem>[];
      _masterPassword = null;
      _state = VaultState.setup;
      _isDemoVault = false;
      _error = null;
      _notify();
    });
    _writeQueue = operation.catchError((_) {});
    try {
      await operation;
    } catch (error) {
      _error = 'Could not delete the vault: $error';
      _notify();
    }
  }

  Future<bool> addItem(VaultItem item) async {
    if (!isUnlocked) return false;
    final previous = List<VaultItem>.from(_items);
    _items = [..._items, item];
    final version = ++_itemsVersion;
    _notify();
    final saved = await _saveVault(
      snapshot: _items,
      version: version,
      rollbackItems: previous,
    );
    _notify();
    return saved;
  }

  Future<bool> updateItem(VaultItem item) async {
    if (!isUnlocked) return false;
    final previous = List<VaultItem>.from(_items);
    _items = _items
        .map((current) => current.id == item.id ? item : current)
        .toList();
    final version = ++_itemsVersion;
    _notify();
    final saved = await _saveVault(
      snapshot: _items,
      version: version,
      rollbackItems: previous,
    );
    _notify();
    return saved;
  }

  Future<bool> deleteItem(String id) async {
    if (!isUnlocked) return false;
    final generation = _unlockGeneration;
    await clearClipboard();
    if (!isUnlocked || _disposed || generation != _unlockGeneration) {
      return false;
    }
    final previous = List<VaultItem>.from(_items);
    _items = _items.where((item) => item.id != id).toList();
    final version = ++_itemsVersion;
    _notify();
    final saved = await _saveVault(
      snapshot: _items,
      version: version,
      rollbackItems: previous,
    );
    _notify();
    return saved;
  }

  Future<void> toggleFavorite(VaultItem item) async {
    await updateItem(
      item.copyWith(favorite: !item.favorite, updatedAt: DateTime.now()),
    );
  }

  Future<void> markUsed(VaultItem item) async {
    await updateItem(item.copyWith(lastUsedAt: DateTime.now()));
  }

  void setFilter(VaultFilter value) {
    if (_filter == value) return;
    _filter = value;
    _notify();
  }

  void setSearchQuery(String value) {
    if (_searchQuery == value) return;
    _searchQuery = value;
    _notify();
  }

  Future<void> setAutoLockMinutes(int value) async {
    _autoLockMinutes = min(1440, max(1, value));
    await _preferences?.setInt(_autoLockMinutesKey, _autoLockMinutes);
    _notify();
  }

  Future<void> setBiometricPreference(bool value) async {
    _biometricPreference = value;
    await _preferences?.setBool(_biometricKey, value);
    _notify();
  }

  Future<void> setPrivacyMode(bool value) async {
    _privacyMode = value;
    await _preferences?.setBool(_privacyModeKey, value);
    _notify();
  }

  Future<void> copySecret(String secret) async {
    if (_disposed || !isUnlocked || _backgroundAt != null) return;
    final generation = ++_clipboardGeneration;
    String? token;
    var copied = false;
    final operation = _clipboardWriteQueue.then((_) async {
      if (_disposed || generation != _clipboardGeneration) return;
      try {
        token = await _clipboardChannel.invokeMethod<String>('copy', secret);
      } on MissingPluginException {
        await Clipboard.setData(ClipboardData(text: secret));
      }
      copied = true;
    });
    _clipboardWriteQueue = operation.catchError((_) {});
    try {
      await operation;
    } catch (_) {
      return;
    }
    if (!copied) return;
    if (_disposed || generation != _clipboardGeneration) {
      unawaited(_queueClipboardCleanup(secret, token));
      return;
    }
    _lastCopiedSecret = secret;
    _lastClipboardToken = token;
    _clipboardTimer?.cancel();
    _clipboardTimer = Timer(const Duration(seconds: 30), () {
      if (generation == _clipboardGeneration) unawaited(clearClipboard());
    });
    _notify();
  }

  Future<void> _queueClipboardCleanup(String expected, String? token) {
    final operation = _clipboardWriteQueue.then((_) async {
      try {
        if (token != null) {
          await _clipboardChannel.invokeMethod<void>('clearIfOwned', token);
          return;
        }
        final current = await Clipboard.getData('text/plain');
        if (current?.text == expected) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (error) {
        debugPrint('VaultController: Failed to clean clipboard: $error');
      }
    });
    _clipboardWriteQueue = operation.catchError((_) {});
    return operation;
  }

  Future<void> clearClipboard() async {
    final expected = _lastCopiedSecret;
    final token = _lastClipboardToken;
    _clipboardGeneration++;
    _lastCopiedSecret = null;
    _lastClipboardToken = null;
    _clipboardTimer?.cancel();
    _clipboardTimer = null;
    _notify();
    if (expected == null) return;
    await _queueClipboardCleanup(expected, token);
  }

  Future<bool> _saveVault({
    required List<VaultItem> snapshot,
    required int version,
    required List<VaultItem> rollbackItems,
  }) async {
    final password = _masterPassword;
    if (password == null) return false;

    final immutableSnapshot = List<VaultItem>.unmodifiable(snapshot);
    _pendingSaves++;
    _isSaving = true;
    _notify();

    final operation = _writeQueue.then((_) async {
      if (_disposed) return false;
      try {
        // Encrypt the immutable snapshot, never the live collection.
        final envelope = await _crypto.encrypt(
          items: immutableSnapshot,
          masterPassword: password,
        );
        await _storage.writeEnvelope(envelope);
        _envelope = envelope;
        _error = null;
        return true;
      } catch (error) {
        if (_itemsVersion == version && _state == VaultState.unlocked) {
          _items = List<VaultItem>.from(rollbackItems);
          _healthVersion = -1;
        }
        _error = 'Could not secure the vault. Your previous save is intact.';
        debugPrint('VaultController: save failed: $error');
        return false;
      }
    });
    _writeQueue = operation.then<void>((_) {}, onError: (_, _) {});

    try {
      return await operation;
    } finally {
      _pendingSaves--;
      _isSaving = _pendingSaves > 0;
      _notify();
    }
  }

  String? validateMasterPassword(String value) {
    if (value.length < 12) return 'Use at least 12 characters.';
    if (!value.contains(RegExp(r'[A-Z]'))) return 'Add an uppercase letter.';
    if (!value.contains(RegExp(r'[a-z]'))) return 'Add a lowercase letter.';
    if (!value.contains(RegExp(r'[0-9]'))) return 'Add a number.';
    return null;
  }

  static String generatePassword({int length = 20}) {
    const lowercase = 'abcdefghijkmnopqrstuvwxyz';
    const uppercase = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const numbers = '23456789';
    const symbols = '!@#%^&*_-+=?';
    final all = '$lowercase$uppercase$numbers$symbols';
    final random = Random.secure();
    final chars = <String>[
      lowercase[random.nextInt(lowercase.length)],
      uppercase[random.nextInt(uppercase.length)],
      numbers[random.nextInt(numbers.length)],
      symbols[random.nextInt(symbols.length)],
    ];
    while (chars.length < length) {
      chars.add(all[random.nextInt(all.length)]);
    }
    chars.shuffle(random);
    return chars.join();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      // Do not let an in-flight unlock/setup reveal secrets after leaving the app.
      _unlockGeneration++;
      _backgroundAt ??= DateTime.now();
      if (isUnlocked && _backgroundLockTimer == null) {
        final remaining =
            Duration(minutes: _autoLockMinutes) -
            DateTime.now().difference(_backgroundAt!);
        _backgroundLockTimer = Timer(
          remaining.isNegative ? Duration.zero : remaining,
          lock,
        );
      }
      unawaited(clearClipboard());
    }
    if (state == AppLifecycleState.resumed) {
      _backgroundLockTimer?.cancel();
      _backgroundLockTimer = null;
      final backgroundAt = _backgroundAt;
      _backgroundAt = null;
      if (backgroundAt != null &&
          isUnlocked &&
          DateTime.now().difference(backgroundAt).inMinutes >=
              _autoLockMinutes) {
        lock();
      }
    }
  }

  @override
  void dispose() {
    if (_lastCopiedSecret != null) unawaited(clearClipboard());
    _disposed = true;
    _unlockGeneration++;
    _clipboardGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    _clipboardTimer?.cancel();
    _backgroundLockTimer?.cancel();
    _lastCopiedSecret = null;
    _items = <VaultItem>[];
    _masterPassword = null;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
