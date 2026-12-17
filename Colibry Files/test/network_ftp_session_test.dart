import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_files/models/network_location.dart';
import 'package:zenith_files/providers/file_provider.dart';
import 'package:zenith_files/services/network_ftp_session.dart';
import 'package:zenith_files/services/network_transfer.dart';
import 'package:zenith_files/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeFtpServer server;
  late Directory temporaryDirectory;

  setUp(() async {
    server = _FakeFtpServer();
    await server.start();
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'zenith_ftp_test_',
    );
  });

  tearDown(() async {
    await server.close();
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test(
    'lists, downloads, uploads, renames, and deletes remote files',
    () async {
      server.files['report with spaces.txt'] = utf8.encode('remote bytes');
      server.directories.add('photos');

      final session = await NetworkFtpSession.connect(
        NetworkLocation(
          id: 'test-server',
          name: 'Test server',
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
          username: 'test-user',
          protocol: NetworkProtocol.ftp,
        ),
        'test-password',
      );
      addTearDown(session.close);

      final entries = await session.listDirectory();
      expect(entries.map((entry) => entry.name), [
        'photos',
        'report with spaces.txt',
      ]);
      expect(entries.first.isDirectory, isTrue);
      expect(entries.last.size, utf8.encode('remote bytes').length);

      final destination = File(p.join(temporaryDirectory.path, 'download.txt'));
      expect(
        await session.download('report with spaces.txt', destination),
        isTrue,
      );
      expect(await destination.readAsString(), 'remote bytes');

      final upload = File(p.join(temporaryDirectory.path, 'upload.txt'));
      await upload.writeAsString('uploaded bytes');
      expect(await session.upload(upload), isTrue);
      expect(utf8.decode(server.files['upload.txt']!), 'uploaded bytes');

      expect(await session.rename('upload.txt', 'renamed.txt'), isTrue);
      expect(server.files.containsKey('upload.txt'), isFalse);
      expect(server.files.containsKey('renamed.txt'), isTrue);
      expect(await session.deleteFile('renamed.txt'), isTrue);
      expect(server.files.containsKey('renamed.txt'), isFalse);

      expect(await session.makeDirectory('empty folder'), isTrue);
      await session.enterDirectory('empty folder');
      expect(await session.currentDirectory(), '/empty folder');
      await session.goToParent();
      expect(await session.currentDirectory(), '/');
      expect(await session.deleteEmptyDirectory('empty folder'), isTrue);
    },
  );

  test(
    'clipboard moves local files to FTP and copies remote files back',
    () async {
      SharedPreferences.setMockInitialValues({});
      final provider = FileProvider(SettingsService());
      addTearDown(provider.dispose);
      final location = parseNetworkUrl(
        'ftp://user@127.0.0.1:${server.port}',
      ).location;
      final session = await NetworkFtpSession.connect(location, 'password');
      addTearDown(session.close);
      final file = File(p.join(temporaryDirectory.path, 'notes.txt'));
      await file.writeAsString('clipboard bytes');
      await provider.navigateTo(temporaryDirectory.path);

      provider.copyToClipboard(paths: [file.path], move: true);
      expect(await provider.pasteClipboard(remoteDestination: session), isNull);
      expect(await file.exists(), isFalse);
      final remote = (await session.listDirectory()).single;
      provider.queueRemote(
        RemoteTransferItem(location, '/', remote, 'password'),
        move: false,
      );
      expect(await provider.pasteClipboard(), isNull);
      expect(await file.readAsString(), 'clipboard bytes');
      expect(provider.hasClipboard, isFalse);

      provider.copyToClipboard(paths: [file.path], move: true);
      expect(
        await provider.pasteClipboard(remoteDestination: session),
        contains('exists'),
      );
      expect(await file.exists(), isTrue);
      expect(provider.hasClipboard, isTrue);
    },
  );

  test('remote multi-copy keeps only failed items for retry', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = FileProvider(SettingsService());
    addTearDown(provider.dispose);
    final location = parseNetworkUrl(
      'ftp://user@127.0.0.1:${server.port}',
    ).location;
    final session = await NetworkFtpSession.connect(location, 'password');
    addTearDown(session.close);
    server.files['one.txt'] = utf8.encode('one');
    server.files['two.txt'] = utf8.encode('two');
    await provider.navigateTo(temporaryDirectory.path);
    final entries = await session.listDirectory();
    provider.queueRemoteItems(
      entries.map(
        (entry) => RemoteTransferItem(location, '/', entry, 'password'),
      ),
      move: false,
    );
    expect(provider.clipboardCount, 2);
    server.files.remove('two.txt');
    expect(await provider.pasteClipboard(), contains('1 item(s)'));
    expect(
      await File(p.join(temporaryDirectory.path, 'one.txt')).readAsString(),
      'one',
    );
    expect(provider.clipboardCount, 1);
    server.files['two.txt'] = utf8.encode('two');
    expect(await provider.pasteClipboard(), isNull);
    expect(
      await File(p.join(temporaryDirectory.path, 'two.txt')).readAsString(),
      'two',
    );
    expect(provider.hasClipboard, isFalse);
    expect(server.files.keys, containsAll(['one.txt', 'two.txt']));
  });

  test('remote multi-move transfers each item on the same server', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = FileProvider(SettingsService());
    addTearDown(provider.dispose);
    final location = parseNetworkUrl(
      'ftp://user@127.0.0.1:${server.port}',
    ).location;
    final session = await NetworkFtpSession.connect(location, 'password');
    addTearDown(session.close);
    server.files['first.txt'] = utf8.encode('first');
    server.files['second.txt'] = utf8.encode('second');
    final entries = await session.listDirectory();
    expect(await session.makeDirectory('Incoming'), isTrue);
    await session.enterDirectory('Incoming');
    provider.queueRemoteItems(
      entries.map(
        (entry) => RemoteTransferItem(location, '/', entry, 'password'),
      ),
      move: true,
    );
    expect(
      await provider.pasteClipboard(
        remoteDestination: session,
        destinationLocation: location,
        remotePath: '/Incoming',
      ),
      isNull,
    );
    expect(server.files['first.txt'], isNull);
    expect(server.files['second.txt'], isNull);
    expect(utf8.decode(server.files['Incoming/first.txt']!), 'first');
    expect(utf8.decode(server.files['Incoming/second.txt']!), 'second');
    expect(provider.hasClipboard, isFalse);
  });

  test('a move never removes files that appeared after the upload', () async {
    final root = await Directory(
      p.join(temporaryDirectory.path, 'folder'),
    ).create();
    final original = await File(
      p.join(root.path, 'original.txt'),
    ).writeAsString('copied');
    final snapshot = {
      root.path: await root.stat(),
      original.path: await original.stat(),
    };
    final newFile = await File(
      p.join(root.path, 'new.txt'),
    ).writeAsString('new');
    expect(
      await NetworkTransfer.removeLocalCopied(root.path, snapshot),
      isFalse,
    );
    expect(await original.exists(), isFalse);
    expect(await newFile.readAsString(), 'new');
  });

  test('moves a folder tree through FTP and keeps its nested files', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = FileProvider(SettingsService());
    addTearDown(provider.dispose);
    final location = parseNetworkUrl(
      'ftp://user@127.0.0.1:${server.port}',
    ).location;
    final session = await NetworkFtpSession.connect(location, 'password');
    addTearDown(session.close);
    await provider.navigateTo(temporaryDirectory.path);
    final folder = Directory(p.join(temporaryDirectory.path, 'Photos'));
    final nested = await Directory(
      p.join(folder.path, '2026'),
    ).create(recursive: true);
    await File(p.join(nested.path, 'notes.txt')).writeAsString('nested bytes');

    provider.copyToClipboard(paths: [folder.path], move: true);
    expect(await provider.pasteClipboard(remoteDestination: session), isNull);
    expect(await folder.exists(), isFalse);
    expect(utf8.decode(server.files['Photos/2026/notes.txt']!), 'nested bytes');
    expect(
      server.directories.any((name) => name.startsWith('.colibry')),
      isFalse,
    );

    final entry = (await session.listDirectory()).single;
    expect(await session.makeDirectory('Incoming'), isTrue);
    await session.enterDirectory('Incoming');
    provider.queueRemote(
      RemoteTransferItem(location, '/', entry, 'password'),
      move: true,
    );
    expect(
      await provider.pasteClipboard(
        remoteDestination: session,
        destinationLocation: location,
        remotePath: '/Incoming',
      ),
      isNull,
    );
    expect(server.files, contains('Incoming/Photos/2026/notes.txt'));
    expect(server.directories, isNot(contains('Photos')));

    final relocated = (await session.listDirectory()).single;
    provider.queueRemote(
      RemoteTransferItem(location, '/Incoming', relocated, 'password'),
      move: true,
    );
    expect(await provider.pasteClipboard(), isNull);
    expect(
      await File(p.join(nested.path, 'notes.txt')).readAsString(),
      'nested bytes',
    );
    expect(server.directories, {'Incoming'});
    expect(server.files, isEmpty);
  });
}

class _FakeFtpServer {
  ServerSocket? _controlServer;
  ServerSocket? _passiveServer;
  final Set<Socket> _controlSockets = {};
  final Set<Socket> _dataSockets = {};
  final Map<String, List<int>> files = {};
  final Set<String> directories = {};
  final Map<Socket, String> _directories = {};
  final Map<Socket, String> _renames = {};

  int get port => _controlServer!.port;

  Future<void> start() async {
    _controlServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _controlServer!.listen(_acceptControl);
  }

  void _acceptControl(Socket socket) {
    _controlSockets.add(socket);
    _directories[socket] = '/';
    socket.write('220-Colibry test server\r\n220 ');
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 70), () {
        socket.write('Ready\r\n');
      }),
    );
    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => unawaited(_handleCommand(socket, line)));
  }

  Future<void> _handleCommand(Socket control, String line) async {
    final separator = line.indexOf(' ');
    final command = (separator < 0 ? line : line.substring(0, separator))
        .toUpperCase();
    final argument = separator < 0 ? '' : line.substring(separator + 1);
    final working = _directories[control]!;
    final absolute = p.posix.normalize(p.posix.join(working, argument));
    final key = absolute.substring(1);

    switch (command) {
      case 'USER':
        control.write('331 Password required\r\n');
        break;
      case 'PASS':
        control.write('230 Login successful\r\n');
        break;
      case 'TYPE':
        control.write('200 Transfer type accepted\r\n');
        break;
      case 'PWD':
        control.write('257 "$working" is current directory\r\n');
        break;
      case 'PASV':
        await _passiveServer?.close();
        _passiveServer = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        final dataPort = _passiveServer!.port;
        control.write(
          '227 Entering Passive Mode (127,0,0,1,${dataPort ~/ 256},${dataPort % 256})\r\n',
        );
        break;
      case 'LIST':
        await _sendListing(control);
        break;
      case 'SIZE':
        final content = files[key];
        if (content == null) {
          control.write('550 File unavailable\r\n');
        } else {
          control.write('213 ${content.length}\r\n');
        }
        break;
      case 'RETR':
        await _sendFile(control, key);
        break;
      case 'STOR':
        await _receiveFile(control, key);
        break;
      case 'CWD':
        if (key.isEmpty || directories.contains(key)) {
          _directories[control] = absolute;
          control.write('250 Directory changed\r\n');
        } else {
          control.write('550 Directory unavailable\r\n');
        }
        break;
      case 'MKD':
        directories.add(key);
        control.write('257 Directory created\r\n');
        break;
      case 'RMD':
        final hasChildren = [
          ...directories,
          ...files.keys,
        ].any((name) => name.startsWith('$key/'));
        final removed = !hasChildren && directories.remove(key);
        control.write(
          removed ? '250 Directory removed\r\n' : '550 Missing\r\n',
        );
        break;
      case 'RNFR':
        if (files.containsKey(key) || directories.contains(key)) {
          _renames[control] = key;
        }
        control.write(
          _renames.containsKey(control)
              ? '350 Ready for destination\r\n'
              : '550 File unavailable\r\n',
        );
        break;
      case 'RNTO':
        final oldName = _renames.remove(control);
        final content = oldName == null ? null : files.remove(oldName);
        if (content != null) {
          files[key] = content;
          control.write('250 File renamed\r\n');
        } else if (oldName != null && directories.remove(oldName)) {
          directories.add(key);
          for (final name
              in directories
                  .where((name) => name.startsWith('$oldName/'))
                  .toList()) {
            directories
              ..remove(name)
              ..add('$key${name.substring(oldName.length)}');
          }
          for (final name
              in files.keys
                  .where((name) => name.startsWith('$oldName/'))
                  .toList()) {
            files['$key${name.substring(oldName.length)}'] = files.remove(
              name,
            )!;
          }
          control.write('250 Directory renamed\r\n');
        } else {
          control.write('550 File unavailable\r\n');
        }
        break;
      case 'DELE':
        final removed = files.remove(key) != null;
        control.write(removed ? '250 File deleted\r\n' : '550 Missing\r\n');
        break;
      case 'QUIT':
        control.write('221 Goodbye\r\n');
        await control.flush();
        await control.close();
        return;
      default:
        control.write('502 Unsupported command\r\n');
        break;
    }
    await control.flush();
  }

  Future<Socket> _acceptData() async {
    final passive = _passiveServer;
    _passiveServer = null;
    if (passive == null) throw StateError('No passive data socket is open.');
    try {
      final socket = await passive.first.timeout(const Duration(seconds: 5));
      _dataSockets.add(socket);
      return socket;
    } finally {
      await passive.close();
    }
  }

  Future<void> _sendListing(Socket control) async {
    final data = await _acceptData();
    control.write('150 Opening data connection\r\n');
    final listing = StringBuffer();
    final prefix = _directories[control] == '/'
        ? ''
        : '${_directories[control]!.substring(1)}/';
    bool child(String path) =>
        path.startsWith(prefix) && !path.substring(prefix.length).contains('/');
    for (final name in directories.where(child)) {
      listing.writeln(
        'drwxr-xr-x 2 owner group 0 Jan 01 2024 ${p.posix.basename(name)}',
      );
    }
    for (final entry in files.entries.where((entry) => child(entry.key))) {
      listing.writeln(
        '-rw-r--r-- 1 owner group ${entry.value.length} Jan 01 2024 ${p.posix.basename(entry.key)}',
      );
    }
    data.write(listing.toString());
    await data.flush();
    await data.close();
    _dataSockets.remove(data);
    control.write('226 Listing complete\r\n');
  }

  Future<void> _sendFile(Socket control, String name) async {
    final content = files[name];
    if (content == null) {
      control.write('550 File unavailable\r\n');
      return;
    }
    final data = await _acceptData();
    control.write('150 Opening data connection\r\n');
    data.add(content);
    await data.flush();
    await data.close();
    _dataSockets.remove(data);
    control.write('226 Transfer complete\r\n');
  }

  Future<void> _receiveFile(Socket control, String name) async {
    final data = await _acceptData();
    control.write('150 Opening data connection\r\n');
    final builder = BytesBuilder(copy: false);
    await for (final chunk in data) {
      builder.add(chunk);
    }
    _dataSockets.remove(data);
    files[name] = builder.takeBytes();
    control.write('226 Transfer complete\r\n');
  }

  Future<void> close() async {
    await _controlServer?.close();
    await _passiveServer?.close();
    for (final socket in _controlSockets) {
      socket.destroy();
    }
    for (final socket in _dataSockets) {
      socket.destroy();
    }
  }
}
