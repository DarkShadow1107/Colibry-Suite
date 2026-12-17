import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:zenith_password_manager/models/vault_item.dart';
import 'package:zenith_password_manager/services/vault_crypto_service.dart';

void main() {
  final item = VaultItem(
    id: 'item-1',
    type: VaultItemType.login,
    title: 'Example',
    username: 'user@example.com',
    password: 'Correct!Horse9Battery',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 2),
    lastUsedAt: null,
  );

  test('encrypts and decrypts a vault without exposing plaintext', () async {
    final crypto = VaultCryptoService();
    final envelope = await crypto.encrypt(
      items: [item],
      masterPassword: 'Strong-Master9Password',
    );

    expect(envelope, isNot(contains(item.password)));
    final decrypted = await crypto.decrypt(
      envelope: envelope,
      masterPassword: 'Strong-Master9Password',
    );
    expect(decrypted, hasLength(1));
    expect(decrypted.single.toJson(), item.toJson());
  });

  test('rejects empty passwords and malformed envelopes', () async {
    final crypto = VaultCryptoService();
    expect(
      () => crypto.encrypt(items: [item], masterPassword: ''),
      throwsArgumentError,
    );
    expect(
      () => crypto.decrypt(
        envelope: jsonEncode({'format': 'zenith-vault-2'}),
        masterPassword: 'Strong-Master9Password',
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('opens a version 1 envelope produced outside the app', () async {
    final envelope = jsonEncode({
      'format': 'zenith-vault-1',
      'kdf': 'PBKDF2-HMAC-SHA256-210000',
      'salt': 'AAECAwQFBgcICQoLDA0ODw==',
      'nonce': 'EBESExQVFhcYGRob',
      'cipherText': 'wpyvAhB/T1w+kND6XdWh/ujWZrYJSiNn',
      'mac': 'ewJnsclLYRshJuji85HlfA==',
    });
    expect(
      await VaultCryptoService().decrypt(
        envelope: envelope,
        masterPassword: 'legacy-fixture-password',
      ),
      isEmpty,
    );
  });
}
