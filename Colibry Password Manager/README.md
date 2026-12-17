# Zenith Vault

Zenith Vault is the local-first password manager for the Zenith Suite. Version `0.95 Beta` combines a Bitwarden-style encrypted vault with a Google Password Manager-style security center and generator.

## Included in this beta

- AES-256-GCM encrypted vault envelopes stored through `flutter_secure_storage`.
- PBKDF2-HMAC-SHA256 key derivation with a fresh salt on every save.
- Master password setup and unlock flows; the master password is never persisted.
- Logins, cards, identities, secure notes, favorites, search, folders, and local password health checks.
- Secure password generator using `Random.secure()`.
- Clipboard clearing after 30 seconds and configurable lifecycle auto-lock.
- Suite themes, reduce-motion setting, privacy masking, encrypted backup/import entry points.
- Android release project with ABI split settings, registered in the root build and ARM64 collection scripts.

The first-run starter vault is made from clearly labeled sample data. Uncheck it to create an empty vault.

## Security boundary

This beta is intentionally local-first. It does not sync secrets, implement account recovery, or claim that a forgotten master password can be reset. Android backup is disabled for vault storage. Autofill and passkey provider integration are staged behind the import/settings surface for the next beta milestone.
