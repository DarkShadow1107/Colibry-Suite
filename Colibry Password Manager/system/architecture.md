# Zenith Vault architecture

```text
Master password
      |
      v
PBKDF2-HMAC-SHA256 + random salt (210,000 rounds)
      |
      v
AES-256-GCM encrypt(JSON vault items) + random nonce
      |
      v
FlutterSecureStorage opaque envelope
```

The controller keeps the master password only for the current unlocked session so that edits can be re-encrypted. Locking clears the in-memory items and password. The storage adapter never parses the envelope. Lifecycle auto-lock, masked secrets, clipboard expiry, and Android backup exclusion form the second line of defense around the encrypted payload.
