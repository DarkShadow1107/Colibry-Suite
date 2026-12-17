import 'dart:io';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:mime/mime.dart' as mime_pkg;
import 'package:path/path.dart' as p;

enum FileCategory { image, video, audio, document, archive, apk, other }

class FileItem {
  final String name;
  late final String sortName = name.toLowerCase();
  final String path;
  final bool isDirectory;
  final int size;
  final DateTime modifiedDate;
  final String extension;
  final String mimeType;
  final bool isHidden;
  bool isFavorite;

  FileItem({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.size,
    required this.modifiedDate,
    required this.extension,
    required this.mimeType,
    required this.isHidden,
    this.isFavorite = false,
  });

  factory FileItem.fromFileSystemEntity(FileSystemEntity entity) {
    final stat = entity.statSync();
    return FileItem.fromFileStat(entity, stat);
  }

  /// Builds an item from an already-read stat result.
  ///
  /// Directory scans use this constructor after awaiting `entity.stat()` so
  /// filesystem work does not block Flutter's UI isolate with `statSync()`.
  factory FileItem.fromFileStat(FileSystemEntity entity, FileStat stat) {
    final isDir = stat.type == FileSystemEntityType.directory;
    final ext = isDir ? '' : p.extension(entity.path).toLowerCase();
    final mimeTypeValue = isDir
        ? 'inode/directory'
        : (mime_pkg.lookupMimeType(entity.path) ?? 'application/octet-stream');

    final name = p.basename(entity.path);
    return FileItem(
      name: name,
      path: entity.path,
      isDirectory: isDir,
      size: stat.size,
      modifiedDate: stat.modified,
      extension: ext,
      mimeType: mimeTypeValue,
      isHidden: name.startsWith('.'),
    );
  }

  String get formattedSize {
    if (isDirectory) return '--';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  IconData get icon {
    if (isDirectory) return LucideIcons.folder;
    switch (typeCategory) {
      case FileCategory.image:
        return LucideIcons.image;
      case FileCategory.video:
        return LucideIcons.video;
      case FileCategory.audio:
        return LucideIcons.music;
      case FileCategory.document:
        return LucideIcons.fileText;
      case FileCategory.archive:
        return LucideIcons.archive;
      case FileCategory.apk:
        return LucideIcons.package;
      case FileCategory.other:
        return LucideIcons.file;
    }
  }

  Color get iconColor {
    if (isDirectory) return const Color(0xFFFFCC00);
    switch (typeCategory) {
      case FileCategory.image:
        return const Color(0xFF00FF88);
      case FileCategory.video:
        return const Color(0xFFFF2E93);
      case FileCategory.audio:
        return const Color(0xFF8A2BE2);
      case FileCategory.document:
        return const Color(0xFF1E88E5);
      case FileCategory.archive:
        return const Color(0xFFFFA500);
      case FileCategory.apk:
        return const Color(0xFF00E5FF);
      case FileCategory.other:
        return const Color(0xB3FFFFFF);
    }
  }

  FileCategory get typeCategory {
    if (isDirectory) return FileCategory.other;
    if (mimeType.startsWith('image/')) return FileCategory.image;
    if (mimeType.startsWith('video/')) return FileCategory.video;
    if (mimeType.startsWith('audio/')) return FileCategory.audio;
    if (extension == '.apk') return FileCategory.apk;
    if ([
      '.zip',
      '.rar',
      '.7z',
      '.tar',
      '.gz',
      '.bz2',
      '.xz',
      '.tgz',
    ].contains(extension)) {
      return FileCategory.archive;
    }
    if ([
      '.pdf',
      '.doc',
      '.docx',
      '.xls',
      '.xlsx',
      '.ppt',
      '.pptx',
      '.txt',
      '.csv',
      '.rtf',
      '.odt',
      '.ods',
      '.odp',
      '.md',
    ].contains(extension)) {
      return FileCategory.document;
    }
    if ([
      '.jpg',
      '.jpeg',
      '.png',
      '.gif',
      '.bmp',
      '.webp',
      '.svg',
      '.ico',
      '.heic',
      '.heif',
      '.raw',
      '.tiff',
    ].contains(extension)) {
      return FileCategory.image;
    }
    if ([
      '.mp4',
      '.mkv',
      '.avi',
      '.mov',
      '.wmv',
      '.flv',
      '.webm',
      '.m4v',
      '.3gp',
      '.ts',
    ].contains(extension)) {
      return FileCategory.video;
    }
    if ([
      '.mp3',
      '.wav',
      '.flac',
      '.aac',
      '.ogg',
      '.wma',
      '.m4a',
      '.opus',
      '.amr',
    ].contains(extension)) {
      return FileCategory.audio;
    }
    return FileCategory.other;
  }

  FileItem copyWith({
    String? name,
    String? path,
    bool? isDirectory,
    int? size,
    DateTime? modifiedDate,
    String? extension,
    String? mimeType,
    bool? isHidden,
    bool? isFavorite,
  }) {
    return FileItem(
      name: name ?? this.name,
      path: path ?? this.path,
      isDirectory: isDirectory ?? this.isDirectory,
      size: size ?? this.size,
      modifiedDate: modifiedDate ?? this.modifiedDate,
      extension: extension ?? this.extension,
      mimeType: mimeType ?? this.mimeType,
      isHidden: isHidden ?? this.isHidden,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}
