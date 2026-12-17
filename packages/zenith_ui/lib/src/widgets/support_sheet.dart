import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_metadata.dart';
import '../support_content.dart';
import '../theme/text_styles.dart';

enum ZenithLegalDocument { privacy, terms }

ZenithSupportProfile _profileOrLegacy({
  ZenithSupportProfile? profile,
  ZenithAppMetadata? metadata,
}) {
  if (profile != null) return profile;
  if (metadata != null) return ZenithSupportProfile.fromMetadata(metadata);
  throw ArgumentError('A support profile or legacy metadata is required.');
}

/// Opens the dedicated support page for an app.
///
/// The class name is retained for source compatibility with the original
/// support entry point. Privacy and terms are deliberately not rendered here;
/// settings screens open those documents as separate actions.
class ZenithSupportSheet extends StatelessWidget {
  final ZenithSupportProfile? profile;
  final ZenithAppMetadata? metadata;

  const ZenithSupportSheet({super.key, this.profile, this.metadata})
    : assert(profile != null || metadata != null);

  static Future<void> show(
    BuildContext context, {
    ZenithSupportProfile? profile,
    ZenithAppMetadata? metadata,
  }) {
    final resolved = _profileOrLegacy(profile: profile, metadata: metadata);
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ZenithHelpFeedbackScreen(profile: resolved),
      ),
    );
  }

  ZenithSupportProfile get resolvedProfile =>
      _profileOrLegacy(profile: profile, metadata: metadata);

  @override
  Widget build(BuildContext context) {
    return ZenithHelpFeedbackScreen(profile: resolvedProfile);
  }
}

/// Shared renderer for the four required support sections and contact actions.
class ZenithHelpFeedbackScreen extends StatefulWidget {
  final ZenithSupportProfile? profile;
  final ZenithAppMetadata? metadata;

  const ZenithHelpFeedbackScreen({super.key, this.profile, this.metadata})
    : assert(profile != null || metadata != null);

  ZenithSupportProfile get resolvedProfile =>
      _profileOrLegacy(profile: profile, metadata: metadata);

  @override
  State<ZenithHelpFeedbackScreen> createState() =>
      _ZenithHelpFeedbackScreenState();
}

class _ZenithHelpFeedbackScreenState extends State<ZenithHelpFeedbackScreen> {
  final _messageController = TextEditingController();
  ZenithSupportMailTopic? _sendingTopic;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send(ZenithSupportMailTopic topic) async {
    final profile = widget.resolvedProfile;
    setState(() => _sendingTopic = topic);
    final uri = profile.mailUri(topic: topic, message: _messageController.text);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await Clipboard.setData(ClipboardData(text: profile.supportEmail));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'No mail app found. ${profile.supportEmail} was copied.',
              ),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _sendingTopic = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.resolvedProfile;
    final visual = profile.theme;
    final onBackground = visual.background.computeLuminance() > 0.5
        ? const Color(0xFF182033)
        : Colors.white;
    final muted = onBackground.withValues(alpha: 0.68);
    final border = visual.accent.withValues(alpha: 0.28);

    return Scaffold(
      backgroundColor: visual.background,
      appBar: AppBar(
        title: const Text('Help & Feedback'),
        backgroundColor: Colors.transparent,
        foregroundColor: onBackground,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          _SupportHeader(
            profile: profile,
            foreground: onBackground,
            muted: muted,
          ),
          const SizedBox(height: 16),
          _CapabilityCard(
            profile: profile,
            foreground: onBackground,
            muted: muted,
            border: border,
          ),
          const SizedBox(height: 14),
          for (final section in profile.sections) ...[
            _SupportSectionCard(
              section: section,
              foreground: onBackground,
              muted: muted,
              accent: visual.accent,
              surface: visual.surface,
              border: border,
              contact: section.title == 'Contact Us'
                  ? _ContactPanel(
                      profile: profile,
                      foreground: onBackground,
                      muted: muted,
                      accent: visual.accent,
                      sendingTopic: _sendingTopic,
                      onSend: _send,
                      messageController: _messageController,
                    )
                  : null,
            ),
            if (section != profile.sections.last) const SizedBox(height: 14),
          ],
          const SizedBox(height: 8),
          Center(
            child: Text(
              '${profile.displayName}  ·  ${profile.displayVersion}',
              style: GlassTextStyles.labelSmall.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportHeader extends StatelessWidget {
  final ZenithSupportProfile profile;
  final Color foreground;
  final Color muted;

  const _SupportHeader({
    required this.profile,
    required this.foreground,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    final visual = profile.theme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            visual.accent.withValues(alpha: 0.88),
            visual.accentSecondary.withValues(alpha: 0.72),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: visual.accent.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            profile.theme.name.toUpperCase(),
            style: GlassTextStyles.labelSmall.copyWith(
              color: _onAccent(visual.accent),
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            profile.displayName,
            style: GlassTextStyles.titleMedium.copyWith(
              color: _onAccent(visual.accent),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${profile.displayVersion}  ·  practical help for this app',
            style: GlassTextStyles.bodySmall.copyWith(
              color: _onAccent(visual.accent).withValues(alpha: 0.74),
            ),
          ),
        ],
      ),
    );
  }
}

class _CapabilityCard extends StatelessWidget {
  final ZenithSupportProfile profile;
  final Color foreground;
  final Color muted;
  final Color border;

  const _CapabilityCard({
    required this.profile,
    required this.foreground,
    required this.muted,
    required this.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      decoration: BoxDecoration(
        color: profile.theme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'WHAT THIS APP DOES',
            style: GlassTextStyles.labelSmall.copyWith(
              color: profile.theme.accent,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          ...profile.capabilities.map(
            (capability) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.check,
                    size: 15,
                    color: profile.theme.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      capability,
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: muted,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportSectionCard extends StatelessWidget {
  final ZenithSupportSection section;
  final Color foreground;
  final Color muted;
  final Color accent;
  final Color surface;
  final Color border;
  final Widget? contact;

  const _SupportSectionCard({
    required this.section,
    required this.foreground,
    required this.muted,
    required this.accent,
    required this.surface,
    required this.border,
    this.contact,
  });

  IconData get _icon {
    return switch (section.title) {
      'Getting Started' => LucideIcons.rocket,
      'Features & Tips' => LucideIcons.sparkles,
      'Troubleshooting' => LucideIcons.wrench,
      'Contact Us' => LucideIcons.mail,
      _ => LucideIcons.helpCircle,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
      decoration: BoxDecoration(
        color: surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_icon, size: 18, color: accent),
              const SizedBox(width: 9),
              Text(
                section.title,
                style: GlassTextStyles.titleSmall.copyWith(color: foreground),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...section.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.body,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: muted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (contact != null) contact!,
        ],
      ),
    );
  }
}

class _ContactPanel extends StatelessWidget {
  final ZenithSupportProfile profile;
  final Color foreground;
  final Color muted;
  final Color accent;
  final ZenithSupportMailTopic? sendingTopic;
  final ValueChanged<ZenithSupportMailTopic> onSend;
  final TextEditingController messageController;

  const _ContactPanel({
    required this.profile,
    required this.foreground,
    required this.muted,
    required this.accent,
    required this.sendingTopic,
    required this.onSend,
    required this.messageController,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add optional context once, then choose the kind of message to send.',
          style: GlassTextStyles.bodySmall.copyWith(color: muted, height: 1.45),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: messageController,
          minLines: 3,
          maxLines: 7,
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(color: foreground),
          decoration: InputDecoration(
            labelText: 'Description (optional)',
            labelStyle: TextStyle(color: muted),
            hintText: 'What should we know?',
            hintStyle: TextStyle(color: muted.withValues(alpha: 0.72)),
            alignLabelWithHint: true,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: accent.withValues(alpha: 0.28)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: accent),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          profile.supportEmail,
          style: GlassTextStyles.bodySmall.copyWith(color: accent),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ContactButton(
              label: 'Send feedback',
              icon: LucideIcons.messageCircle,
              accent: accent,
              enabled: sendingTopic == null,
              busy: sendingTopic == ZenithSupportMailTopic.feedback,
              onPressed: () => onSend(ZenithSupportMailTopic.feedback),
            ),
            _ContactButton(
              label: 'Report a bug',
              icon: LucideIcons.bug,
              accent: accent,
              enabled: sendingTopic == null,
              busy: sendingTopic == ZenithSupportMailTopic.bug,
              onPressed: () => onSend(ZenithSupportMailTopic.bug),
            ),
            _ContactButton(
              label: 'Request a feature',
              icon: LucideIcons.lightbulb,
              accent: accent,
              enabled: sendingTopic == null,
              busy: sendingTopic == ZenithSupportMailTopic.feature,
              onPressed: () => onSend(ZenithSupportMailTopic.feature),
            ),
          ],
        ),
      ],
    );
  }
}

class _ContactButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color accent;
  final bool enabled;
  final bool busy;
  final VoidCallback onPressed;

  const _ContactButton({
    required this.label,
    required this.icon,
    required this.accent,
    required this.enabled,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: enabled ? onPressed : null,
      icon: busy
          ? SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            )
          : Icon(icon, size: 15),
      label: Text(busy ? 'Preparing...' : label),
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        side: BorderSide(color: accent.withValues(alpha: 0.5)),
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    );
  }
}

/// Shared renderer for one profile's privacy policy or terms of use.
class ZenithLegalDocumentScreen extends StatelessWidget {
  final ZenithSupportProfile? profile;
  final ZenithAppMetadata? metadata;
  final ZenithLegalDocument document;

  const ZenithLegalDocumentScreen({
    super.key,
    this.profile,
    this.metadata,
    required this.document,
  }) : assert(profile != null || metadata != null);

  ZenithSupportProfile get resolvedProfile =>
      _profileOrLegacy(profile: profile, metadata: metadata);

  @override
  Widget build(BuildContext context) {
    final profile = resolvedProfile;
    final visual = profile.theme;
    final privacy = document == ZenithLegalDocument.privacy;
    final foreground = visual.background.computeLuminance() > 0.5
        ? const Color(0xFF182033)
        : Colors.white;
    final muted = foreground.withValues(alpha: 0.7);
    final sections = privacy
        ? <ZenithLegalSection>[
            ZenithLegalSection('Overview', profile.privacy.overview),
            ZenithLegalSection(
              'Stored on this device',
              profile.privacy.localData.join('\n'),
            ),
            ZenithLegalSection(
              'Permissions and platform access',
              profile.privacy.permissions.join('\n'),
            ),
            ZenithLegalSection(
              'Network and services',
              profile.networkServices.join('\n'),
            ),
            ZenithLegalSection('Your choices', profile.privacy.userChoices),
            ZenithLegalSection(
              'Contact',
              'For privacy questions, contact ${profile.supportEmail}. Include only the information needed to answer the question.',
            ),
          ]
        : <ZenithLegalSection>[
            ZenithLegalSection('Overview', profile.terms.overview),
            ...profile.terms.sections,
            ZenithLegalSection(
              'Changes and contact',
              'The revision shown above identifies the copy currently available in ${profile.displayName}. Questions can be sent to ${profile.supportEmail}.',
            ),
          ];

    return Scaffold(
      backgroundColor: visual.background,
      appBar: AppBar(
        title: Text(privacy ? 'Privacy Policy' : 'Terms of Use'),
        backgroundColor: Colors.transparent,
        foregroundColor: foreground,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: visual.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: visual.accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  style: GlassTextStyles.titleSmall.copyWith(color: foreground),
                ),
                const SizedBox(height: 6),
                Text(
                  'Effective ${profile.legalRevision.effectiveDate}  ·  revision ${profile.legalRevision.revision}  ·  ${profile.displayVersion}',
                  style: GlassTextStyles.bodySmall.copyWith(color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...sections.map(
            (section) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
                decoration: BoxDecoration(
                  color: visual.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: visual.accent.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.title,
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: visual.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      section.body,
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: muted,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _onAccent(Color color) =>
    color.computeLuminance() > 0.5 ? Colors.black : Colors.white;
