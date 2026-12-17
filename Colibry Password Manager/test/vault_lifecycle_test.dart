import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_password_manager/models/vault_item.dart';
import 'package:zenith_password_manager/providers/vault_controller.dart';
import 'package:zenith_password_manager/services/vault_crypto_service.dart';
import 'package:zenith_password_manager/services/vault_storage.dart';

class _Storage extends VaultStorage {
  _Storage([this.envelope = 'encrypted-vault']);

  String? envelope;

  @override
  Future<String?> readEnvelope() async => envelope;

  @override
  Future<void> writeEnvelope(String value) async => envelope = value;
}

class _Crypto extends VaultCryptoService {
  final decryptResult = Completer<List<VaultItem>>();
  final encryptResult = Completer<String>();

  @override
  Future<List<VaultItem>> decrypt({
    required String envelope,
    required String masterPassword,
  }) => decryptResult.future;

  @override
  Future<String> encrypt({
    required List<VaultItem> items,
    required String masterPassword,
  }) => encryptResult.future;
}

class _RecoveryStorage extends _Storage {
  _RecoveryStorage() : super('damaged-primary');

  @override
  Future<String?> readBackupEnvelope() async => 'verified-backup';

  @override
  Future<void> restoreVerifiedBackup(String value) async => envelope = value;
}

class _RecoveryCrypto extends VaultCryptoService {
  @override
  Future<List<VaultItem>> decrypt({
    required String envelope,
    required String masterPassword,
  }) async {
    if (envelope != 'verified-backup') throw const FormatException();
    return [];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('backgrounding invalidates an in-flight vault unlock', () async {
    SharedPreferences.setMockInitialValues({});
    final crypto = _Crypto();
    final controller = VaultController(storage: _Storage(), crypto: crypto);
    addTearDown(controller.dispose);
    await controller.init();
    expect(controller.isLocked, isTrue);

    final pending = controller.unlock('correct password');
    controller.didChangeAppLifecycleState(AppLifecycleState.paused);
    crypto.decryptResult.complete([]);

    expect(await pending, isFalse);
    expect(controller.isLocked, isTrue);
    expect(controller.items, isEmpty);
    expect(controller.failedUnlockAttempts, 0);
  });

  test(
    'a verified backup repairs the primary before unlock succeeds',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = _RecoveryStorage();
      final controller = VaultController(
        storage: storage,
        crypto: _RecoveryCrypto(),
      );
      addTearDown(controller.dispose);
      await controller.init();

      expect(await controller.unlock('backup password'), isTrue);
      expect(storage.envelope, 'verified-backup');
      expect(await storage.readBackupEnvelope(), 'verified-backup');
    },
  );

  test(
    'backgrounding during setup saves the vault but leaves it locked',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = _Storage(null);
      final crypto = _Crypto();
      final controller = VaultController(storage: storage, crypto: crypto);
      addTearDown(controller.dispose);
      await controller.init();
      expect(controller.isSetup, isTrue);

      final pending = controller.createVault(
        masterPassword: 'LongEnoughPassword1',
        includeSampleItems: false,
      );
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      crypto.encryptResult.complete('new-encrypted-vault');

      expect(await pending, isFalse);
      expect(storage.envelope, 'new-encrypted-vault');
      expect(controller.isLocked, isTrue);
      expect(controller.items, isEmpty);
    },
  );
}
