import 'package:flutter/material.dart';
import 'package:zenith_ui/support.dart';

/// Phone keeps its dedicated route while sharing the richer phone profile and
/// renderer with the rest of the suite.
class HelpFeedbackScreen extends StatelessWidget {
  const HelpFeedbackScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ZenithHelpFeedbackScreen(profile: ZenithSupportProfiles.phone);
  }
}
