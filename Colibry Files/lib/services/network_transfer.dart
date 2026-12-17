import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../models/network_location.dart';
import 'file_service.dart';
import 'network_ftp_session.dart';

class RemoteTransferItem {
  final NetworkLocation location;
  final String directory;
  final RemoteFileEntry entry;
  final String _password;

  RemoteTransferItem(this.location, this.directory, this.entry, this._password);

  Future<NetworkFtpSession> connect() =>
      NetworkFtpSession.connect(location, _password, resumeAt: directory);

  bool isOn(NetworkLocation other) =>
      location.host.toLowerCase() == other.host.toLowerCase() &&
      location.port == other.port &&
      location.username == other.username &&
      location.protocol == other.protocol;
}

class NetworkTransfer {
  static Future<void> checkDestination(
    NetworkFtpSession session,
    String name,
  ) async {
    if (await session.nameExists(name)) {
      throw FileSystemException('A remote item with this name exists', name);
    }
  }

  static Future<void> upload(
    NetworkFtpSession session,
    String path, {
    Map<String, FileStat>? snapshot,
  }) async {
    final name = p.basename(path);
    if (!await FileService.canTransfer(path)) {
      throw FileSystemException('Choose a regular file or folder', name);
    }
    await checkDestination(session, name);
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.file) {
      if (snapshot != null) snapshot[path] = await FileStat.stat(path);
      if (!await session.upload(File(path), replace: false)) {
        throw FileSystemException('Could not upload', name);
      }
      return;
    }
    if (type != FileSystemEntityType.directory) {
      throw FileSystemException(
        'Only regular files and folders can be uploaded',
        name,
      );
    }
    final random = Random.secure();
    final staging =
        '.colibry-folder-${List.generate(16, (_) => random.nextInt(16).toRadixString(16)).join()}';
    if (!await session.makeDirectory(staging)) {
      throw FileSystemException('Could not stage the remote folder', name);
    }
    var published = false;
    try {
      await session.enterDirectory(staging);
      try {
        await _uploadContents(session, Directory(path), 0, snapshot);
      } finally {
        await session.goToParent();
      }
      await checkDestination(session, name);
      published = await session.rename(staging, name);
      if (!published) {
        throw FileSystemException('Could not publish the upload', name);
      }
    } finally {
      if (!published) {
        try {
          await _removeStaging(session, staging, 0);
        } catch (_) {
          // Leave only the staging folder if the connection is unavailable.
        }
      }
    }
  }

  static Future<void> _uploadContents(
    NetworkFtpSession session,
    Directory source,
    int depth,
    Map<String, FileStat>? snapshot,
  ) async {
    _checkDepth(depth);
    if (snapshot != null) snapshot[source.path] = await source.stat();
    await for (final entity in source.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (entity is File) {
        if (snapshot != null) snapshot[entity.path] = await entity.stat();
        if (await session.upload(entity)) continue;
      }
      if (entity is! Directory || !await session.makeDirectory(name)) {
        throw FileSystemException('Could not upload folder contents', name);
      }
      await session.enterDirectory(name);
      try {
        await _uploadContents(session, entity, depth + 1, snapshot);
      } finally {
        await session.goToParent();
      }
    }
  }

  static Future<bool> removeLocalCopied(
    String path,
    Map<String, FileStat> snapshot,
  ) async {
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return true;
    final original = snapshot[path];
    if (original == null ||
        original.type != type ||
        !await FileService.canTransfer(path)) {
      return false;
    }
    if (type == FileSystemEntityType.file) {
      final current = await FileStat.stat(path);
      return current.size == original.size &&
          current.modified == original.modified &&
          await FileService.deleteFile(path);
    }
    if (type != FileSystemEntityType.directory) return false;
    var complete = true;
    await for (final child in Directory(path).list(followLinks: false)) {
      complete = await removeLocalCopied(child.path, snapshot) && complete;
    }
    return complete &&
        await FileService.deleteDirectory(path, recursive: false);
  }

  static Future<void> _removeStaging(
    NetworkFtpSession session,
    String name,
    int depth,
  ) async {
    _checkDepth(depth);
    await session.enterDirectory(name);
    try {
      for (final entry in await session.listDirectory()) {
        if (entry.isDirectory) {
          await _removeStaging(session, entry.name, depth + 1);
        } else {
          await session.deleteFile(entry.name);
        }
      }
    } finally {
      await session.goToParent();
    }
    await session.deleteEmptyDirectory(name);
  }

  static Future<void> download(
    NetworkFtpSession session,
    RemoteFileEntry entry,
    String path,
    Map<String, RemoteFileEntry> snapshot, {
    int depth = 0,
  }) async {
    _checkDepth(depth);
    snapshot[path] = entry;
    if (!entry.isDirectory) {
      final file = File(path);
      if (!await session.download(entry.name, file) ||
          (entry.size != null && await file.length() != entry.size)) {
        throw FileSystemException(
          'The remote download was incomplete',
          entry.name,
        );
      }
      return;
    }
    await Directory(path).create();
    await session.enterDirectory(entry.name);
    try {
      for (final child in await session.listDirectory()) {
        await download(
          session,
          child,
          p.join(path, child.name),
          snapshot,
          depth: depth + 1,
        );
      }
    } finally {
      await session.goToParent();
    }
  }

  /// Delete only entries that were copied and still match the local snapshot.
  /// Unexpected or changed remote entries remain at the source.
  static Future<bool> removeCopied(
    NetworkFtpSession session,
    RemoteFileEntry entry,
    String path,
    Map<String, RemoteFileEntry> snapshot, {
    int depth = 0,
  }) async {
    _checkDepth(depth);
    final entries = await session.listDirectory();
    final matches = entries.where((item) => item.name == entry.name);
    if (matches.isEmpty) return true;
    final current = matches.first;
    if (current.isDirectory != entry.isDirectory) return false;
    if (!entry.isDirectory) {
      if (current.size != entry.size ||
          current.modified != entry.modified ||
          (current.size != null && current.size != await File(path).length())) {
        return false;
      }
      return session.deleteFile(entry.name);
    }
    await session.enterDirectory(entry.name);
    var complete = true;
    try {
      for (final child in await session.listDirectory()) {
        final childPath = p.join(path, child.name);
        final original = snapshot[childPath];
        complete =
            original != null &&
            await removeCopied(
              session,
              original,
              childPath,
              snapshot,
              depth: depth + 1,
            ) &&
            complete;
      }
    } finally {
      await session.goToParent();
    }
    return complete && await session.deleteEmptyDirectory(entry.name);
  }

  static void _checkDepth(int depth) {
    if (depth >= 64) {
      throw const FileSystemException('Folder nesting is too deep');
    }
  }
}
