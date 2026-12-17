# Bundled PRoot Runtime

This directory contains the pinned ARM64 runtime packaged by Colibry Desktop
(`Zenith Mirror`).

- Upstream: <https://github.com/oonid/pr>
- Commit: `1a951a9a581d7d267f4c28cbd846604723749ba7`
- Binary layout: `android/proot-engine/src/main/jniLibs/arm64-v8a`
- License: copied from the same commit as `LICENSE`

| File | SHA-256 |
| --- | --- |
| `libpr-cli.so` | `aedcd12ac05b56b9a86357a7fd7a58f80b2fde7786313adf06fe08add3c8d42f` |
| `libproot-loader.so` | `bb6a367bdce77a5778f8462b2f0fb46d03bf3c1ef4779ff463b06339ab08f607` |
| `libproot.so` | `7cfa5d44c7b263ce25bf4433cd4911fb2a61a483189b08fffe4dca23f916a9c4` |

Only the three ARM64 binaries and the upstream multi-license text are vendored.
The corresponding source, dependency revisions, and build scripts are available
at the upstream commit above. `build_all.ps1` verifies these SHA-256 pin before
starting a Desktop build, and Gradle repeats the same check before packaging.
