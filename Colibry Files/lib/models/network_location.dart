enum NetworkProtocol { ftp, ftps }

({NetworkLocation location, String? password}) parseNetworkUrl(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      !const {'ftp', 'ftps'}.contains(uri.scheme) ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw const FormatException('Enter an ftp:// or ftps:// folder URL.');
  }
  final userInfo = uri.userInfo.split(':');
  final location = NetworkLocation(
    id: 'url',
    name: uri.host,
    host: uri.host,
    port: uri.hasPort ? uri.port : 21,
    username: userInfo.first.isEmpty
        ? 'anonymous'
        : Uri.decodeComponent(userInfo.first),
    protocol: uri.scheme == 'ftps' ? NetworkProtocol.ftps : NetworkProtocol.ftp,
    startDirectory: Uri.decodeComponent(uri.path),
  );
  final password = userInfo.length < 2
      ? null
      : Uri.decodeComponent(userInfo.skip(1).join(':'));
  if (!location.isValid ||
      (password?.contains(RegExp(r'[\x00\r\n]')) ?? false)) {
    throw const FormatException(
      'The folder URL contains invalid connection details.',
    );
  }
  return (location: location, password: password);
}

class NetworkLocation {
  final String id;
  final String name;
  final String host;
  final int port;
  final String username;
  final NetworkProtocol protocol;
  final String startDirectory;

  const NetworkLocation({
    required this.id,
    required this.name,
    required this.host,
    required this.port,
    required this.username,
    required this.protocol,
    this.startDirectory = '',
  });

  bool get isSecure => protocol == NetworkProtocol.ftps;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'host': host,
    'port': port,
    'username': username,
    'protocol': protocol.name,
    'startDirectory': startDirectory,
  };

  static NetworkLocation? fromJson(Object? value) {
    if (value is! Map) return null;
    try {
      final data = Map<String, Object?>.from(value);
      final location = NetworkLocation(
        id: data['id'] as String,
        name: data['name'] as String,
        host: data['host'] as String,
        port: (data['port'] as num).toInt(),
        username: data['username'] as String,
        protocol: NetworkProtocol.values.byName(data['protocol'] as String),
        startDirectory: data['startDirectory'] as String? ?? '',
      );
      return location.isValid ? location : null;
    } catch (_) {
      return null;
    }
  }

  bool get isValid =>
      id.trim().isNotEmpty &&
      name.trim().isNotEmpty &&
      host.trim().isNotEmpty &&
      !host.contains(RegExp(r'[/\\@\s]')) &&
      !host.contains('://') &&
      port > 0 &&
      port <= 65535 &&
      username.trim().isNotEmpty &&
      !username.contains('\u0000') &&
      !username.contains('\r') &&
      !username.contains('\n') &&
      !startDirectory.contains('\u0000') &&
      !startDirectory.contains('\r') &&
      !startDirectory.contains('\n');
}

class RemoteFileEntry {
  final String name;
  final bool isDirectory;
  final int? size;
  final DateTime? modified;

  const RemoteFileEntry({
    required this.name,
    required this.isDirectory,
    this.size,
    this.modified,
  });
}
