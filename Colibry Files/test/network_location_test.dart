import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_files/models/network_location.dart';

void main() {
  const location = NetworkLocation(
    id: 'server-1',
    name: 'Home NAS',
    host: 'nas.example.test',
    port: 21,
    username: 'alex',
    protocol: NetworkProtocol.ftps,
    startDirectory: '/shared',
  );

  test('saved connection metadata round-trips without credentials', () {
    final encoded = jsonEncode(location.toJson());
    final restored = NetworkLocation.fromJson(jsonDecode(encoded));

    expect(restored?.id, location.id);
    expect(restored?.host, location.host);
    expect(restored?.protocol, NetworkProtocol.ftps);
    expect(encoded, isNot(contains('password')));
    expect(encoded, isNot(contains('secret')));
  });

  test('connection validation rejects URI/user-info and invalid ports', () {
    expect(location.isValid, isTrue);
    expect(
      const NetworkLocation(
        id: 'bad',
        name: 'Bad host',
        host: 'ftp://example.test',
        port: 21,
        username: 'alex',
        protocol: NetworkProtocol.ftp,
      ).isValid,
      isFalse,
    );
    expect(
      const NetworkLocation(
        id: 'bad-port',
        name: 'Bad port',
        host: 'example.test',
        port: 70000,
        username: 'alex',
        protocol: NetworkProtocol.ftp,
      ).isValid,
      isFalse,
    );
  });

  test('malformed saved connection records are ignored', () {
    expect(NetworkLocation.fromJson({'id': 42}), isNull);
    expect(NetworkLocation.fromJson({'id': 'bad', 'protocol': 'sftp'}), isNull);
  });

  test('FTP URLs decode a starting folder and keep the password separate', () {
    final result = parseNetworkUrl(
      'ftps://alex:p%3Ass@example.test:2121/My%20Files/',
    );
    expect(result.location.startDirectory, '/My Files/');
    expect(result.location.username, 'alex');
    expect(result.location.port, 2121);
    expect(result.location.isSecure, isTrue);
    expect(result.password, 'p:ss');
    expect(result.location.toJson(), isNot(contains('password')));
    expect(
      () => parseNetworkUrl('https://example.test/'),
      throwsFormatException,
    );
    expect(
      () => parseNetworkUrl('ftp://example.test/A%0AB'),
      throwsFormatException,
    );
  });
}
