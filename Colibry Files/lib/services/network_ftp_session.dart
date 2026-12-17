import 'dart:io';
import 'dart:math';

import 'package:ftpconnect/ftpconnect.dart';
import 'package:path/path.dart' as p;

import '../models/network_location.dart';

class NetworkFtpSession {
  final FTPConnect _client;
  bool _closed = false;

  NetworkFtpSession._(this._client);

  static Future<NetworkFtpSession> connect(
    NetworkLocation location,
    String password, {
    String? resumeAt,
  }) async {
    if (!location.isValid) {
      throw const FormatException('Invalid server details.');
    }
    if (password.contains('\u0000') ||
        password.contains('\r') ||
        password.contains('\n')) {
      throw const FormatException(
        'The password contains unsupported characters.',
      );
    }
    final client = FTPConnect(
      location.host,
      port: location.port,
      user: location.username,
      pass: password,
      showLog: false,
      securityType: location.isSecure ? SecurityType.ftpes : SecurityType.ftp,
      timeout: 20,
      transferMode: TransferMode.passive,
      listCommand: ListCommand.list,
    );
    bool connected;
    try {
      connected = await client.connect().timeout(const Duration(seconds: 25));
    } catch (_) {
      client.abort();
      rethrow;
    }
    if (!connected) {
      try {
        await client.disconnect();
      } catch (_) {}
      throw const SocketException(
        'The server rejected the connection or login.',
      );
    }

    final session = NetworkFtpSession._(client);
    try {
      final directory = resumeAt ?? location.startDirectory.trim();
      if (directory.isNotEmpty) {
        if (directory.contains(RegExp(r'[\x00\r\n]'))) {
          throw const FormatException('Invalid remote directory.');
        }
        final changed = await client.changeDirectory(directory);
        if (!changed) {
          throw const FileSystemException(
            'The starting folder is unavailable.',
          );
        }
      }
    } catch (_) {
      await session.close();
      rethrow;
    }
    return session;
  }

  Future<List<RemoteFileEntry>> listDirectory() async {
    _ensureOpen();
    final entries = await _client.listDirectoryContent();
    final result = <RemoteFileEntry>[];
    for (final entry in entries) {
      final name = entry.name;
      if (name == '.' || name == '..' || !_isSafeName(name)) continue;
      final isDirectory = entry.type == FTPEntryType.dir;
      if (!isDirectory && entry.type != FTPEntryType.file) continue;
      result.add(
        RemoteFileEntry(
          name: name,
          isDirectory: isDirectory,
          size: entry.size,
          modified: entry.modifyTime,
        ),
      );
    }
    result.sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName == 0 ? a.name.compareTo(b.name) : byName;
    });
    return result;
  }

  Future<bool> nameExists(String name) async {
    _ensureSafeName(name);
    return (await _client.listDirectoryContent()).any(
      (entry) => entry.name == name,
    );
  }

  Future<void> enterDirectory(String name) async {
    _ensureSafeName(name);
    if (!await _client.changeDirectory(name)) {
      throw FileSystemException('Could not open folder', name);
    }
  }

  Future<void> goToParent() async {
    _ensureOpen();
    if (!await _client.changeDirectory('..')) {
      throw const FileSystemException('The server did not allow moving up.');
    }
  }

  Future<String> currentDirectory() async {
    _ensureOpen();
    return _client.currentDirectory();
  }

  Future<bool> makeDirectory(String name) async {
    _ensureSafeName(name);
    return _client.makeDirectory(name);
  }

  Future<bool> deleteFile(String name) async {
    _ensureSafeName(name);
    return _client.deleteFile(name);
  }

  Future<bool> deleteEmptyDirectory(String name) async {
    _ensureSafeName(name);
    return _client.deleteEmptyDirectory(name);
  }

  Future<bool> rename(String oldName, String newName) async {
    _ensureSafeName(oldName);
    _ensureSafeName(newName);
    return _client.rename(oldName, newName);
  }

  Future<bool> moveFrom(String directory, String name) async {
    _ensureSafeName(name);
    if (!p.posix.isAbsolute(directory) ||
        directory.contains(RegExp(r'[\x00\r\n]'))) {
      throw const FormatException(
        'The server did not report an absolute folder.',
      );
    }
    return _client.rename(p.posix.join(directory, name), name);
  }

  Future<bool> download(
    String remoteName,
    File destination, {
    FileProgress? onProgress,
  }) async {
    _ensureSafeName(remoteName);
    _ensureOpen();
    return _client.downloadFile(
      remoteName,
      destination,
      onProgress: onProgress,
    );
  }

  Future<bool> upload(
    File source, {
    FileProgress? onProgress,
    bool replace = true,
  }) async {
    _ensureOpen();
    if (!await source.exists()) return false;
    final expectedSize = await source.length();
    final name = p.basename(source.path);
    _ensureSafeName(name);
    final random = Random.secure();
    final suffix = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final stagingName = '.colibry-$suffix.part';
    var published = false;
    try {
      if (!await _client.uploadFile(
        source,
        sRemoteName: stagingName,
        onProgress: onProgress,
      )) {
        return false;
      }
      _ensureOpen();
      final uploadedSize = await _client.sizeFile(stagingName);
      if (uploadedSize >= 0 && uploadedSize != expectedSize) return false;
      if (!replace && await nameExists(name)) return false;
      published = await _client.rename(stagingName, name);
      return published;
    } finally {
      if (!published && !_closed) {
        try {
          await _client.deleteFile(stagingName);
        } catch (_) {
          // Keep the original transfer error if the server is unavailable.
        }
      }
    }
  }

  void abort() {
    _closed = true;
    _client.abort();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _client.disconnect();
    } catch (_) {
      // Closing is best effort; the control socket may already be gone.
    }
  }

  void _ensureOpen() {
    if (_closed) throw StateError('The remote connection is closed.');
  }

  static bool _isSafeName(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      p.basename(name) == name &&
      !name.contains('/') &&
      !name.contains('\\') &&
      !name.contains('\u0000') &&
      !name.contains('\r') &&
      !name.contains('\n');

  static void _ensureSafeName(String name) {
    if (!_isSafeName(name)) {
      throw const FormatException('The server returned an unsafe file name.');
    }
  }
}
