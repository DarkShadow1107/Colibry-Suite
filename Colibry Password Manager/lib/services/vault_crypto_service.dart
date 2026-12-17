import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../models/vault_item.dart';

/// Encrypts the entire vault before it leaves memory.
///
/// The master password is never written to disk. A fresh salt and nonce are
/// used on every save; AES-GCM authenticates both the ciphertext and its
/// metadata. PBKDF2 is deliberately expensive enough to slow offline guesses
/// while still keeping unlocks responsive on a phone.
class VaultCryptoService {
  static const int _saltLength = 16;
  static const int _kdfIterations = 210000;
  static const int _nonceLength = 12;
  static const int _macLength = 16;
  static const int _maxItems = 5000;
  static const int _maxCipherTextLength = 16 * 1024 * 1024;
  static const int _maxEnvelopeLength = 24 * 1024 * 1024;

  static const _legacyFormat = 'zenith-vault-1';
  static const _format = 'zenith-vault-2';
  static const _algorithm = 'AES-256-GCM';
  static const _kdfName = 'PBKDF2-HMAC-SHA256-210000';

  final AesGcm _cipher = AesGcm.with256bits();
  final Pbkdf2 _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _kdfIterations,
    bits: 256,
  );

  Future<String> encrypt({
    required List<VaultItem> items,
    required String masterPassword,
  }) async {
    if (masterPassword.isEmpty) {
      throw ArgumentError('Master password cannot be empty');
    }
    if (items.length > _maxItems) {
      throw const FormatException('Vault contains too many items');
    }
    final salt = _randomBytes(_saltLength);
    final key = await _deriveKey(masterPassword, salt);
    final payload = utf8.encode(
      jsonEncode({
        'version': 2,
        'itemCount': items.length,
        'items': items.map((item) => item.toJson()).toList(),
      }),
    );
    if (payload.length > _maxCipherTextLength) {
      throw const FormatException('Vault payload is too large');
    }
    final saltEncoded = base64Encode(salt);
    final nonce = _randomBytes(_nonceLength);
    final nonceEncoded = base64Encode(nonce);
    final aad = _aad(
      format: _format,
      payloadVersion: 2,
      itemCount: items.length,
      salt: saltEncoded,
      nonce: nonceEncoded,
    );
    final box = await _cipher.encrypt(
      payload,
      secretKey: key,
      nonce: nonce,
      aad: utf8.encode(aad),
    );

    final envelope = jsonEncode({
      'format': _format,
      'algorithm': _algorithm,
      'kdf': _kdfName,
      'payloadVersion': 2,
      'itemCount': items.length,
      'salt': saltEncoded,
      'nonce': nonceEncoded,
      'cipherText': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
      'aad': aad,
    });
    if (envelope.length > _maxEnvelopeLength) {
      throw const FormatException('Vault envelope is too large');
    }
    return envelope;
  }

  Future<List<VaultItem>> decrypt({
    required String envelope,
    required String masterPassword,
  }) async {
    if (masterPassword.isEmpty) {
      throw ArgumentError('Master password cannot be empty');
    }
    if (envelope.length > _maxEnvelopeLength) {
      throw const FormatException('Vault envelope is too large');
    }

    final decoded = jsonDecode(envelope);
    if (decoded is! Map) {
      throw const FormatException('Vault envelope is not an object');
    }
    final json = Map<String, dynamic>.from(decoded);
    final format = json['format'];
    if (format != _format && format != _legacyFormat) {
      throw const FormatException('Unsupported vault format');
    }

    final salt = _decodeBase64(json['salt'], 'salt');
    final nonce = _decodeBase64(json['nonce'], 'nonce');
    final cipherText = _decodeBase64(json['cipherText'], 'cipherText');
    final mac = _decodeBase64(json['mac'], 'mac');
    if (salt.length != _saltLength ||
        nonce.length != _nonceLength ||
        mac.length != _macLength ||
        cipherText.isEmpty ||
        cipherText.length > _maxCipherTextLength) {
      throw const FormatException(
        'Vault envelope has invalid cryptographic sizes',
      );
    }

    final payloadVersion = format == _format
        ? _validatedInt(json['payloadVersion'], 'payloadVersion')
        : 1;
    final itemCount = format == _format
        ? _validatedInt(json['itemCount'], 'itemCount')
        : null;
    if (format == _format) {
      if (json['algorithm'] != _algorithm ||
          json['kdf'] != _kdfName ||
          payloadVersion != 2 ||
          itemCount! < 0 ||
          itemCount > _maxItems) {
        throw const FormatException('Vault envelope metadata is invalid');
      }
    } else if (json['kdf'] != _kdfName || payloadVersion != 1) {
      throw const FormatException('Legacy vault metadata is invalid');
    }

    final saltEncoded = json['salt'] as String;
    final nonceEncoded = json['nonce'] as String;
    final aad = format == _format
        ? _aad(
            format: _format,
            payloadVersion: payloadVersion,
            itemCount: itemCount!,
            salt: saltEncoded,
            nonce: nonceEncoded,
          )
        : null;
    if (aad != null && json['aad'] != aad) {
      throw const FormatException(
        'Vault envelope authentication metadata is invalid',
      );
    }

    final key = await _deriveKey(masterPassword, salt);
    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(mac));
    List<int>? clearText;
    try {
      clearText = await _cipher.decrypt(
        box,
        secretKey: key,
        aad: aad == null ? const [] : utf8.encode(aad),
      );
      final payloadDecoded = jsonDecode(utf8.decode(clearText));
      if (payloadDecoded is! Map) {
        throw const FormatException('Vault payload is not an object');
      }
      final payload = Map<String, dynamic>.from(payloadDecoded);
      if (payload['version'] != payloadVersion ||
          (format == _format && payload['itemCount'] != itemCount)) {
        throw const FormatException('Vault payload metadata is invalid');
      }
      return _decodeItems(payload['items'], expectedCount: itemCount);
    } finally {
      clearText?.fillRange(0, clearText.length, 0);
    }
  }

  String _aad({
    required String format,
    required int payloadVersion,
    required int itemCount,
    required String salt,
    required String nonce,
  }) => '$format|$_algorithm|$_kdfName|$payloadVersion|$itemCount|$salt|$nonce';

  List<int> _decodeBase64(Object? value, String field) {
    if (value is! String ||
        value.isEmpty ||
        value.length > _maxEnvelopeLength) {
      throw FormatException('Vault $field is invalid');
    }
    try {
      return base64Decode(value);
    } on FormatException {
      throw FormatException('Vault $field is invalid');
    }
  }

  int _validatedInt(Object? value, String field) {
    if (value is! int) throw FormatException('Vault $field is invalid');
    return value;
  }

  List<VaultItem> _decodeItems(Object? raw, {int? expectedCount}) {
    if (raw is! List || raw.length > _maxItems) {
      throw const FormatException('Vault item collection is invalid');
    }
    if (expectedCount != null && raw.length != expectedCount) {
      throw const FormatException('Vault item count is invalid');
    }
    final items = <VaultItem>[];
    for (final value in raw) {
      if (value is! Map) {
        throw const FormatException('Vault item is invalid');
      }
      final map = Map<String, dynamic>.from(value);
      if (map['id'] is! String || map['title'] is! String) {
        throw const FormatException('Vault item identity is invalid');
      }
      try {
        items.add(VaultItem.fromJson(map));
      } catch (_) {
        throw const FormatException('Vault item cannot be decoded');
      }
    }
    return items;
  }

  Future<SecretKey> _deriveKey(String password, List<int> salt) {
    return _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
  }

  List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }
}
