import 'package:flutter/material.dart';

enum EventCategory {
  work,
  personal,
  health,
  meeting,
  travel,
  birthday,
  finance,
  other,
}

extension EventCategoryExtension on EventCategory {
  String get displayName {
    switch (this) {
      case EventCategory.work:
        return 'Work';
      case EventCategory.personal:
        return 'Personal';
      case EventCategory.health:
        return 'Health';
      case EventCategory.meeting:
        return 'Meeting';
      case EventCategory.travel:
        return 'Travel';
      case EventCategory.birthday:
        return 'Birthday';
      case EventCategory.finance:
        return 'Finance';
      case EventCategory.other:
        return 'Other';
    }
  }

  Color get color {
    switch (this) {
      case EventCategory.work:
        return const Color(0xFF00E5FF);
      case EventCategory.personal:
        return const Color(0xFF8A2BE2);
      case EventCategory.health:
        return const Color(0xFF00FF88);
      case EventCategory.meeting:
        return const Color(0xFFFFA500);
      case EventCategory.travel:
        return const Color(0xFF1E88E5);
      case EventCategory.birthday:
        return const Color(0xFFFF2E93);
      case EventCategory.finance:
        return const Color(0xFFFFCC00);
      case EventCategory.other:
        return const Color(0xFF80FF00);
    }
  }

  IconData get icon {
    switch (this) {
      case EventCategory.work:
        return Icons.work_outline;
      case EventCategory.personal:
        return Icons.person_outline;
      case EventCategory.health:
        return Icons.favorite_border;
      case EventCategory.meeting:
        return Icons.groups_outlined;
      case EventCategory.travel:
        return Icons.flight_takeoff;
      case EventCategory.birthday:
        return Icons.cake_outlined;
      case EventCategory.finance:
        return Icons.account_balance_wallet_outlined;
      case EventCategory.other:
        return Icons.more_horiz;
    }
  }

  static EventCategory fromIndex(int index) => EventCategory.values[index];

  static EventCategory fromString(String name) {
    return EventCategory.values.firstWhere(
      (c) => c.name == name,
      orElse: () => EventCategory.other,
    );
  }
}
