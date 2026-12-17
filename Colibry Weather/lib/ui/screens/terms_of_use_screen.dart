import 'package:flutter/material.dart';
import 'package:zenith_ui/support.dart';

class TermsOfUseScreen extends StatelessWidget {
  const TermsOfUseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ZenithLegalDocumentScreen(
      profile: ZenithSupportProfiles.weather,
      document: ZenithLegalDocument.terms,
    );
  }
}
