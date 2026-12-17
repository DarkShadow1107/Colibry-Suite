import 'package:flutter/material.dart';

import '../ui/widgets/granite/granite_view.dart';

class InAppBackHandler {
  InAppBackHandler({
    required this.findOpen,
    required this.closeFind,
    required this.canWebViewGoBack,
    required this.webViewGoBack,
    required this.activeTabIsStartPage,
    required this.goToStartPage,
    required this.tabCount,
    required this.closeActiveTab,
  });

  final bool Function() findOpen;
  final VoidCallback closeFind;
  final Future<bool> Function() canWebViewGoBack;
  final Future<void> Function() webViewGoBack;
  final bool Function() activeTabIsStartPage;
  final Future<void> Function() goToStartPage;
  final int Function() tabCount;
  final Future<void> Function() closeActiveTab;

  Future<bool> handle() async {
    if (findOpen()) {
      closeFind();
      return true;
    }

    final nav = _rootNavigatorKey?.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
      return true;
    }

    if (await canWebViewGoBack()) {
      await webViewGoBack();
      return true;
    }

    if (!activeTabIsStartPage()) {
      await goToStartPage();
      return true;
    }

    if (tabCount() > 1) {
      await closeActiveTab();
      return true;
    }

    return false;
  }

  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>();
  static GlobalKey<NavigatorState>? get _rootNavigatorKey =>
      rootNavigatorKey;
}

Future<bool> safeCanGoBack(GraniteController? c) async {
  if (c == null) return false;
  try {
    return c.canGoBack;
  } catch (_) {
    return false;
  }
}

Future<void> safeGoBack(GraniteController? c) async {
  if (c == null) return;
  try {
    await c.goBack();
  } catch (_) {}
}
