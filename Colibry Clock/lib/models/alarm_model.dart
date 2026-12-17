import 'dart:math';

class AlarmModel {
  final String id;
  final int? notificationId;
  final int hour;
  final int minute;
  final bool isEnabled;
  final List<int> repeatDays;
  final String label;
  final int snoozeDuration;
  final bool isPm;
  final String? ringtoneUri;
  final bool vibrationEnabled;
  final List<int> vibrationPattern;

  AlarmModel({
    required this.id,
    this.notificationId,
    required this.hour,
    required this.minute,
    required this.isEnabled,
    required List<int> repeatDays,
    required this.label,
    required this.snoozeDuration,
    required this.isPm,
    this.ringtoneUri,
    this.vibrationEnabled = true,
    List<int> vibrationPattern = const [0, 500, 250, 500],
  })  : repeatDays = List.unmodifiable(repeatDays),
        vibrationPattern = List.unmodifiable(vibrationPattern);

  int get hour24 =>
      isPm ? (hour == 12 ? 12 : hour + 12) : (hour == 12 ? 0 : hour);

  String get timeString {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    final ampm = isPm ? 'PM' : 'AM';
    return '$h:$m $ampm';
  }

  String formatTime(bool use24h) {
    if (use24h) {
      return '${hour24.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    }
    return timeString;
  }

  int get totalMinutes => hour24 * 60 + minute;

  bool get isRepeating => repeatDays.isNotEmpty;

  AlarmModel copyWith({
    String? id,
    int? notificationId,
    int? hour,
    int? minute,
    bool? isEnabled,
    List<int>? repeatDays,
    String? label,
    int? snoozeDuration,
    bool? isPm,
    String? ringtoneUri,
    bool? vibrationEnabled,
    List<int>? vibrationPattern,
  }) {
    return AlarmModel(
      id: id ?? this.id,
      notificationId: notificationId ?? this.notificationId,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      isEnabled: isEnabled ?? this.isEnabled,
      repeatDays: repeatDays ?? this.repeatDays,
      label: label ?? this.label,
      snoozeDuration: snoozeDuration ?? this.snoozeDuration,
      isPm: isPm ?? this.isPm,
      ringtoneUri: ringtoneUri ?? this.ringtoneUri,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      vibrationPattern: vibrationPattern ?? this.vibrationPattern,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'notificationId': notificationId,
        'hour': hour,
        'minute': minute,
        'isEnabled': isEnabled,
        'repeatDays': repeatDays,
        'label': label,
        'snoozeDuration': snoozeDuration,
        'isPm': isPm,
        'ringtoneUri': ringtoneUri,
        'vibrationEnabled': vibrationEnabled,
        'vibrationPattern': vibrationPattern,
        'repeatDaysVersion': 2,
      };

  factory AlarmModel.fromJson(Map<String, dynamic> json) {
    final alarm = tryFromJson(json);
    if (alarm == null) {
      throw const FormatException('Invalid alarm data');
    }
    return alarm;
  }

  /// Parses persisted data without allowing one malformed field to crash the
  /// app. Older versions stored repeat days as 0..6; the scheduler uses the
  /// ISO weekday range 1..7, so the migration is explicit and only applied to
  /// pre-versioned data.
  static AlarmModel? tryFromJson(
    dynamic raw, {
    bool legacyRepeatDays = false,
  }) {
    if (raw is! Map) return null;

    final json = Map<String, dynamic>.from(raw);
    final id = _stringValue(json['id']);
    final rawNotificationId = _intValue(json['notificationId']);
    final notificationId = rawNotificationId != null && rawNotificationId > 0
        ? rawNotificationId
        : null;
    final hour = _intValue(json['hour']);
    final minute = _intValue(json['minute']);
    if (id == null ||
        id.isEmpty ||
        hour == null ||
        hour < 1 ||
        hour > 12 ||
        minute == null ||
        minute < 0 ||
        minute > 59) {
      return null;
    }

    final repeatDays = <int>{};
    final storedDaysVersion = _intValue(json['repeatDaysVersion']);
    final usesLegacyRepeatDays =
        storedDaysVersion == null ? legacyRepeatDays : storedDaysVersion < 2;
    final rawDays = json['repeatDays'];
    if (rawDays is List) {
      for (final value in rawDays) {
        final day = _intValue(value);
        if (day == null) continue;
        final normalizedDay = usesLegacyRepeatDays ? day + 1 : day;
        if (normalizedDay >= 1 && normalizedDay <= 7) {
          repeatDays.add(normalizedDay);
        }
      }
    }

    final rawPattern = json['vibrationPattern'];
    final pattern = rawPattern is List
        ? rawPattern
            .map(_intValue)
            .whereType<int>()
            .where((value) => value >= 0)
            .toList()
        : <int>[];

    final rawLabel = _stringValue(json['label']) ?? '';
    final label = rawLabel.length > 120 ? rawLabel.substring(0, 120) : rawLabel;
    final snooze = _intValue(json['snoozeDuration']) ?? 5;

    return AlarmModel(
      id: id,
      notificationId: notificationId,
      hour: hour,
      minute: minute,
      isEnabled: json['isEnabled'] is bool ? json['isEnabled'] as bool : true,
      repeatDays: repeatDays.toList()..sort(),
      label: label,
      snoozeDuration: snooze.clamp(1, 30).toInt(),
      isPm: json['isPm'] is bool ? json['isPm'] as bool : false,
      ringtoneUri: _stringValue(json['ringtoneUri']),
      vibrationEnabled: json['vibrationEnabled'] is bool
          ? json['vibrationEnabled'] as bool
          : true,
      vibrationPattern: pattern.isEmpty ? const [0, 500, 250, 500] : pattern,
    );
  }

  static String? _stringValue(dynamic value) =>
      value is String ? value.trim() : null;

  static int? _intValue(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  static String generateId() {
    final random = Random.secure().nextInt(0x7fffffff);
    return '${DateTime.now().microsecondsSinceEpoch}-$random';
  }
}
