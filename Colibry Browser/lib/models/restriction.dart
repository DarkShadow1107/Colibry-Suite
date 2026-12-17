import 'package:flutter/foundation.dart';

enum RestrictionType { allowList, blockList, keyword, timeLimit }

@immutable
class Restriction {
  final String id;
  final RestrictionType type;
  final String value; // host for list types, keyword, or 'minutes' as string
  final bool enabled;
  final String? note;

  const Restriction({
    required this.id,
    required this.type,
    required this.value,
    this.enabled = true,
    this.note,
  });

  Restriction copyWith({String? value, bool? enabled, String? note}) =>
      Restriction(
        id: id,
        type: type,
        value: value ?? this.value,
        enabled: enabled ?? this.enabled,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'value': value,
        'enabled': enabled,
        'note': note,
      };

  factory Restriction.fromJson(Map<String, dynamic> j) => Restriction(
        id: j['id'] as String,
        type: RestrictionType.values.firstWhere(
          (t) => t.name == j['type'],
          orElse: () => RestrictionType.blockList,
        ),
        value: (j['value'] ?? '') as String,
        enabled: (j['enabled'] ?? true) as bool,
        note: j['note'] as String?,
      );
}

@immutable
class RestrictionState {
  final bool enabled;
  final String? pinHash; // SHA-256 of PIN
  final List<Restriction> rules;
  final int dailyMinutesLimit; // 0 = no limit
  final int minutesUsedToday;
  final DateTime? usageResetAt;
  final bool forceSafeSearch;
  final bool lockIncognito;
  final bool requirePinToExit;

  const RestrictionState({
    this.enabled = false,
    this.pinHash,
    this.rules = const [],
    this.dailyMinutesLimit = 0,
    this.minutesUsedToday = 0,
    this.usageResetAt,
    this.forceSafeSearch = true,
    this.lockIncognito = false,
    this.requirePinToExit = false,
  });

  RestrictionState copyWith({
    bool? enabled,
    String? pinHash,
    List<Restriction>? rules,
    int? dailyMinutesLimit,
    int? minutesUsedToday,
    DateTime? usageResetAt,
    bool? forceSafeSearch,
    bool? lockIncognito,
    bool? requirePinToExit,
  }) {
    return RestrictionState(
      enabled: enabled ?? this.enabled,
      pinHash: pinHash ?? this.pinHash,
      rules: rules ?? this.rules,
      dailyMinutesLimit: dailyMinutesLimit ?? this.dailyMinutesLimit,
      minutesUsedToday: minutesUsedToday ?? this.minutesUsedToday,
      usageResetAt: usageResetAt ?? this.usageResetAt,
      forceSafeSearch: forceSafeSearch ?? this.forceSafeSearch,
      lockIncognito: lockIncognito ?? this.lockIncognito,
      requirePinToExit: requirePinToExit ?? this.requirePinToExit,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'pinHash': pinHash,
        'rules': rules.map((r) => r.toJson()).toList(),
        'dailyMinutesLimit': dailyMinutesLimit,
        'minutesUsedToday': minutesUsedToday,
        'usageResetAt': usageResetAt?.millisecondsSinceEpoch,
        'forceSafeSearch': forceSafeSearch,
        'lockIncognito': lockIncognito,
        'requirePinToExit': requirePinToExit,
      };

  factory RestrictionState.fromJson(Map<String, dynamic> j) {
    final raw = (j['rules'] as List?) ?? const [];
    return RestrictionState(
      enabled: (j['enabled'] ?? false) as bool,
      pinHash: j['pinHash'] as String?,
      rules: raw
          .whereType<Map>()
          .map((m) => Restriction.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      dailyMinutesLimit: (j['dailyMinutesLimit'] ?? 0) as int,
      minutesUsedToday: (j['minutesUsedToday'] ?? 0) as int,
      usageResetAt: j['usageResetAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(j['usageResetAt'] as int),
      forceSafeSearch: (j['forceSafeSearch'] ?? true) as bool,
      lockIncognito: (j['lockIncognito'] ?? false) as bool,
      requirePinToExit: (j['requirePinToExit'] ?? false) as bool,
    );
  }
}
