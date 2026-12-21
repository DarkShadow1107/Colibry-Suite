/// Centralised app metadata.  Kept in one place so the version string only
/// has to be updated in [version] when we ship a new build.
class AppInfo {
  /// Human-readable version, e.g. "0.95.0".
  final String version;

  /// Build identifier (matches the `+N` suffix in pubspec.yaml), e.g. "1".
  final String build;

  /// Distribution channel — "beta" for v0.95, will become "stable" for v1.0.
  final String channel;

  /// Android package name.
  final String packageName;

  const AppInfo({
    required this.version,
    required this.build,
    required this.channel,
    required this.packageName,
  });

  /// The single source of truth for app metadata.  Bumped together with the
  /// `version:` line in `pubspec.yaml`.
  static const AppInfo current = AppInfo(
    version: '0.96.0',
    build: '100',
    channel: 'beta',
    packageName: 'com.colibry.gallery',
  );
}
