import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small storage boundary so the controller never talks directly to a
/// platform keychain. The encrypted envelope is opaque to this class.
class VaultStorage {
  static const String vaultKey = 'zenith_password_vault_envelope_v1';
  static const String _backupKey = 'zenith_password_vault_envelope_backup';
  static const String _temporaryKey = 'zenith_password_vault_envelope_temp';

  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  Future<String?> readEnvelope() async {
    final primary = await _secureStorage.read(key: vaultKey);
    if (primary != null && primary.isNotEmpty) return primary;
    return _secureStorage.read(key: _backupKey);
  }

  Future<String?> readBackupEnvelope() => _secureStorage.read(key: _backupKey);

  /// Reinstates a backup only after its contents were authenticated by the
  /// caller. Keep the authenticated copy while replacing the damaged primary.
  Future<void> restoreVerifiedBackup(String envelope) async {
    if (await readBackupEnvelope() != envelope) {
      throw StateError('Vault backup changed before recovery');
    }
    await _secureStorage.write(key: vaultKey, value: envelope);
    if (await _secureStorage.read(key: vaultKey) != envelope) {
      throw StateError('Vault restore verification failed');
    }
  }

  Future<void> writeEnvelope(String envelope) async {
    final previous = await _secureStorage.read(key: vaultKey);
    if (previous != null && previous.isNotEmpty) {
      await _secureStorage.write(key: _backupKey, value: previous);
    }

    var primaryWriteStarted = false;
    try {
      await _secureStorage.write(key: _temporaryKey, value: envelope);
      final staged = await _secureStorage.read(key: _temporaryKey);
      if (staged != envelope) {
        throw StateError('Vault staging verification failed');
      }
      primaryWriteStarted = true;
      await _secureStorage.write(key: vaultKey, value: envelope);
      final committed = await _secureStorage.read(key: vaultKey);
      if (committed != envelope) {
        throw StateError('Vault commit verification failed');
      }
    } catch (_) {
      if (primaryWriteStarted) {
        if (previous == null || previous.isEmpty) {
          await _secureStorage.delete(key: vaultKey);
        } else {
          await _secureStorage.write(key: vaultKey, value: previous);
        }
      }
      rethrow;
    } finally {
      try {
        await _secureStorage.delete(key: _temporaryKey);
      } catch (_) {
        // A committed primary envelope is safer than masking the save result
        // because temporary cleanup failed.
      }
    }
  }

  Future<void> deleteVault() async {
    await _secureStorage.delete(key: vaultKey);
    await _secureStorage.delete(key: _backupKey);
    await _secureStorage.delete(key: _temporaryKey);
  }
}
