/// User-facing metadata shared by the suite's help, legal, and footer UI.
class ZenithAppMetadata {
  final String appName;
  final String version;
  final String channel;
  final String supportEmail;
  final String dataSummary;
  final List<String> permissions;
  final List<String> networkServices;

  const ZenithAppMetadata({
    required this.appName,
    this.version = '0.95',
    this.channel = 'Beta',
    this.supportEmail = 'support@zenith.app',
    this.dataSummary =
        'Settings and app content stay on this device unless a feature says otherwise.',
    this.permissions = const <String>[],
    this.networkServices = const <String>[],
  });

  String get displayVersion => '$version $channel';
}
