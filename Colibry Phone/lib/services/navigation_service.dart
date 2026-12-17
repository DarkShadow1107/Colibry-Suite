import 'package:flutter/material.dart';
import 'call_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Opens the lightweight call task instead of pushing the full phone app UI.
void showCallScreenRoute({
  required String number,
  required String name,
  bool isIncoming = false,
}) {
  callService.launchCallActivity(
    number: number,
    name: name,
    incoming: isIncoming,
  );
}
