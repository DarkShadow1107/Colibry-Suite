import 'package:flutter/foundation.dart';

import '../models/site_permission.dart';
import '../services/storage_service.dart';

class SitePermissionsController extends ChangeNotifier {
  SitePermissionsController(this._storage);
  final StorageService _storage;

  List<SitePermissionRule> get all => _storage.sitePermissions;

  SitePermissionDecision? decisionFor(String origin, SitePermission p) {
    for (final r in all) {
      if (r.permission == p && _matches(r.origin, origin)) {
        return r.decision;
      }
    }
    return null;
  }

  bool _matches(String pattern, String origin) {
    if (pattern == origin) return true;
    if (origin.endsWith('.$pattern')) return true;
    return false;
  }

  Future<void> set({
    required String origin,
    required SitePermission permission,
    required SitePermissionDecision decision,
  }) async {
    final list = List<SitePermissionRule>.from(all);
    final idx = list.indexWhere((r) =>
        r.permission == permission && _matches(r.origin, origin));
    final entry = SitePermissionRule(
      origin: origin,
      permission: permission,
      decision: decision,
      updatedAt: DateTime.now(),
    );
    if (idx == -1) {
      list.add(entry);
    } else {
      list[idx] = entry;
    }
    await _storage.setSitePermissions(list);
    notifyListeners();
  }

  Future<void> clearOrigin(String origin) async {
    final list = all.where((r) => r.origin != origin).toList();
    await _storage.setSitePermissions(list);
    notifyListeners();
  }

  Future<void> clearAll() async {
    await _storage.setSitePermissions(const []);
    notifyListeners();
  }

  List<SitePermissionRule> forOrigin(String origin) =>
      all.where((r) => r.origin == origin).toList(growable: false);
}
