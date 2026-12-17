import 'exif_metadata.dart';

enum MediaType { image, video, gif }

class MediaItem {
  final String id;
  final String path;
  final String name;
  final MediaType type;
  final String mimeType;
  final int size;
  final int width;
  final int height;
  final int duration;
  final DateTime modifiedDate;
  final DateTime createdAt;
  bool isFavorite;
  bool isHidden;
  final String albumId;

  /// Lazily-populated EXIF metadata. `null` until something explicitly
  /// calls [loadExif] / [loadExifFromBytes].
  ExifMetadata? exif;
  HistogramData? histogram;

  MediaItem({
    required this.id,
    required this.path,
    required this.name,
    required this.type,
    this.mimeType = '',
    this.size = 0,
    this.width = 0,
    this.height = 0,
    this.duration = 0,
    required this.modifiedDate,
    required this.createdAt,
    this.isFavorite = false,
    this.isHidden = false,
    this.albumId = '',
    this.exif,
    this.histogram,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'path': path,
      'name': name,
      'type': type.name,
      'mimeType': mimeType,
      'size': size,
      'width': width,
      'height': height,
      'duration': duration,
      'modifiedDate': modifiedDate.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'isFavorite': isFavorite,
      'isHidden': isHidden,
      'albumId': albumId,
    };
  }

  factory MediaItem.fromMap(Map<String, dynamic> map) {
    final fallback = DateTime.fromMillisecondsSinceEpoch(0);
    final modified = _dateValue(map['modifiedDate'], fallback);
    final created = _dateValue(map['createdAt'], modified);

    return MediaItem(
      id: _stringValue(map['id'], 'unknown'),
      path: _stringValue(map['path']),
      name: _stringValue(map['name'], 'Unknown'),
      type: MediaType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => MediaType.image,
      ),
      mimeType: _stringValue(map['mimeType']),
      size: _intValue(map['size']),
      width: _intValue(map['width']),
      height: _intValue(map['height']),
      duration: _intValue(map['duration']),
      modifiedDate: modified,
      createdAt: created,
      isFavorite: map['isFavorite'] is bool ? map['isFavorite'] as bool : false,
      isHidden: map['isHidden'] is bool ? map['isHidden'] as bool : false,
      albumId: _stringValue(map['albumId']),
    );
  }

  static String _stringValue(dynamic value, [String fallback = '']) {
    if (value is String && value.isNotEmpty) return value;
    return value?.toString() ?? fallback;
  }

  static int _intValue(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime _dateValue(dynamic value, DateTime fallback) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? fallback;
    return fallback;
  }

  MediaItem copyWith({
    String? id,
    String? path,
    String? name,
    MediaType? type,
    String? mimeType,
    int? size,
    int? width,
    int? height,
    int? duration,
    DateTime? modifiedDate,
    DateTime? createdAt,
    bool? isFavorite,
    bool? isHidden,
    String? albumId,
    ExifMetadata? exif,
    HistogramData? histogram,
  }) {
    return MediaItem(
      id: id ?? this.id,
      path: path ?? this.path,
      name: name ?? this.name,
      type: type ?? this.type,
      mimeType: mimeType ?? this.mimeType,
      size: size ?? this.size,
      width: width ?? this.width,
      height: height ?? this.height,
      duration: duration ?? this.duration,
      modifiedDate: modifiedDate ?? this.modifiedDate,
      createdAt: createdAt ?? this.createdAt,
      isFavorite: isFavorite ?? this.isFavorite,
      isHidden: isHidden ?? this.isHidden,
      albumId: albumId ?? this.albumId,
      exif: exif ?? this.exif,
      histogram: histogram ?? this.histogram,
    );
  }

  String get formattedSize {
    if (size <= 0) return 'Unknown';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String get formattedDuration {
    if (duration <= 0) return '';
    final d = Duration(seconds: duration);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h}h ${m}m ${s}s';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  String get extension {
    final idx = name.lastIndexOf('.');
    if (idx >= 0 && idx < name.length - 1) {
      return name.substring(idx + 1).toLowerCase();
    }
    if (mimeType.isNotEmpty) {
      final slash = mimeType.indexOf('/');
      if (slash >= 0 && slash < mimeType.length - 1) {
        return mimeType.substring(slash + 1).toLowerCase();
      }
    }
    return '';
  }
}
