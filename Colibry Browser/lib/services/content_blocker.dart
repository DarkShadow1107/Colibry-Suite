import '../core/constants.dart';

class ContentBlocker {
  ContentBlocker._();

  static ContentBlocker? _instance;
  List<String> _userHosts = const [];

  static Future<ContentBlocker> instance() async {
    if (_instance != null) return _instance!;
    _instance = ContentBlocker._();
    return _instance!;
  }

  void setUserHosts(List<String> hosts) {
    _userHosts = hosts;
  }

  List<String> get blockedHosts {
    return [
      ...ZenithConstants.defaultBlockHosts.map((h) => h.toLowerCase()),
      ..._userHosts.map((h) => h.trim().toLowerCase()).where((h) => h.isNotEmpty),
    ];
  }

  bool shouldBlock(String url) {
    final lower = url.toLowerCase();
    for (final host in blockedHosts) {
      if (lower.contains(host)) return true;
    }
    return false;
  }
}
