import 'package:flutter/material.dart';
import 'package:zenith_ui/support.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ZenithLegalDocumentScreen(
      profile: ZenithSupportProfiles.weather,
      document: ZenithLegalDocument.privacy,
    );
  }
}
