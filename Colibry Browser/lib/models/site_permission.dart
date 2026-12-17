import 'package:flutter/foundation.dart';

enum SitePermission { camera, microphone, location, notifications, popups, javascript, images, cookies }

extension SitePermissionLabel on SitePermission {
  String get label {
    switch (this) {
      case SitePermission.camera:
        return 'Camera';
      case SitePermission.microphone:
        return 'Microphone';
      case SitePermission.location:
        return 'Location';
      case SitePermission.notifications:
        return 'Notifications';
      case SitePermission.popups:
        return 'Pop-ups';
      case SitePermission.javascript:
        return 'JavaScript';
      case SitePermission.images:
        return 'Images';
      case SitePermission.cookies:
        return 'Cookies';
    }
  }
}

enum SitePermissionDecision { allow, block, ask }

@immutable
class SitePermissionRule {
  final String origin; // host or origin
  final SitePermission permission;
  final SitePermissionDecision decision;
  final DateTime updatedAt;

  const SitePermissionRule({
    required this.origin,
    required this.permission,
    required this.decision,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'origin': origin,
        'permission': permission.name,
        'decision': decision.name,
        'updatedAt': updatedAt.millisecondsSinceEpoch,
      };

  factory SitePermissionRule.fromJson(Map<String, dynamic> j) =>
      SitePermissionRule(
        origin: (j['origin'] ?? '') as String,
        permission: SitePermission.values.firstWhere(
          (p) => p.name == j['permission'],
          orElse: () => SitePermission.camera,
        ),
        decision: SitePermissionDecision.values.firstWhere(
          (d) => d.name == j['decision'],
          orElse: () => SitePermissionDecision.ask,
        ),
        updatedAt:
            DateTime.fromMillisecondsSinceEpoch(j['updatedAt'] as int),
      );
}
