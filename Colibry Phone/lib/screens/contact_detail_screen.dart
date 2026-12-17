import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'edit_contact_screen.dart';
import '../services/whatsapp_service.dart';
import '../services/data_cache.dart';
import '../services/phone_utils.dart';
import '../services/theme_colors.dart';

class ContactDetailScreen extends StatefulWidget {
  final String name;
  final String number;
  final Color avatarColor;
  final Uint8List? contactPhoto;
  final String? contactId;
  final bool isFavorite;

  const ContactDetailScreen({
    super.key,
    required this.name,
    required this.number,
    required this.avatarColor,
    this.contactPhoto,
    this.contactId,
    this.isFavorite = false,
  });

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  late String _name;
  late String _number;
  bool _hasWhatsApp = false;
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _number = widget.number;
    _isFavorite = widget.isFavorite;
    _checkWhatsAppAvailability();
  }

  Future<void> _checkWhatsAppAvailability() async {
    final hasWhatsApp = await whatsAppService.isNumberOnWhatsApp(_number);
    if (mounted) setState(() => _hasWhatsApp = hasWhatsApp);
  }

  Future<void> _openWhatsAppCall() async {
    final cleanNumber = _number.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('whatsapp://call?phone=$cleanNumber');
    final fallback = Uri.parse('https://wa.me/$cleanNumber');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        await launchUrl(fallback, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not launch WhatsApp'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openWhatsAppVideo() async {
    final cleanNumber = _number.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('whatsapp://videocall?phone=$cleanNumber');
    final fallback = Uri.parse('https://wa.me/$cleanNumber?video=true');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        await launchUrl(fallback, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not launch WhatsApp Video'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _sendSMS() async {
    final uri = Uri.parse('sms:$_number');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not launch SMS'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _shareContact() async {
    await SharePlus.instance.share(
      ShareParams(text: '$_name\nPhone: $_number', subject: 'Contact: $_name'),
    );
  }

  void _toggleFavorite() async {
    if (widget.contactId == null) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot update favorite'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    final newStatus = !_isFavorite;
    final success = await dataCache.toggleFavorite(
      widget.contactId!,
      newStatus,
    );
    if (!mounted) return;
    if (success) {
      setState(() => _isFavorite = newStatus);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newStatus ? 'Added to favorites' : 'Removed from favorites',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _editContact() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder:
            (context) => EditContactScreen(
              initialName: _name,
              initialNumber: _number,
              contactId: widget.contactId,
              isNew: false,
            ),
      ),
    );
    if (!mounted) return;
    if (result != null) {
      if (result['deleted'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Contact deleted'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.pop(context);
        }
      } else {
        setState(() {
          _name = result['name'] ?? _name;
          _number = result['number'] ?? _number;
        });
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Contact saved'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        await dataCache.refreshContacts();
      }
    }
  }

  void _showMoreOptions() {
    final colors = context.colors;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (context) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                color: colors.overlay,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withAlpha(100),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ListTile(
                      leading: const Icon(Icons.share_outlined),
                      title: const Text('Share contact'),
                      onTap: () {
                        Navigator.pop(context);
                        _shareContact();
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        _isFavorite ? Icons.star : Icons.star_outline,
                        color: _isFavorite ? Colors.amber : null,
                      ),
                      title: Text(
                        _isFavorite
                            ? 'Remove from favorites'
                            : 'Add to favorites',
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _toggleFavorite();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.copy),
                      title: const Text('Copy number'),
                      onTap: () => Navigator.pop(context),
                    ),
                    const Divider(),
                    ListTile(
                      leading: Icon(Icons.block, color: colors.destructive),
                      title: Text(
                        'Block number',
                        style: TextStyle(color: colors.destructive),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Number blocked'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.scaffold,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isFavorite ? Icons.star : Icons.star_outline,
              color: _isFavorite ? colors.favorite : null,
            ),
            onPressed: _toggleFavorite,
          ),
          IconButton(icon: const Icon(Icons.edit), onPressed: _editContact),
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: _showMoreOptions,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            // Avatar
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: widget.avatarColor.withAlpha(30),
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.avatarColor.withAlpha(50),
                  width: 2,
                ),
                image:
                    widget.contactPhoto != null
                        ? DecorationImage(
                          image: MemoryImage(widget.contactPhoto!),
                          fit: BoxFit.cover,
                        )
                        : null,
              ),
              child:
                  widget.contactPhoto != null
                      ? null
                      : Center(
                        child: Text(
                          _name[0].toUpperCase(),
                          style: TextStyle(
                            fontSize: 48,
                            color: widget.avatarColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
            ),
            const SizedBox(height: 24),
            Text(
              _name,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _number,
              style: TextStyle(fontSize: 18, color: colors.textSecondary),
            ),
            const SizedBox(height: 48),
            // Action buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: colors.inputBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildActionButton(
                      icon: Icons.call,
                      label: 'Call',
                      color: colors.success,
                      onTap: () async {
                        final cleanNumber = PhoneUtils.cleanPhoneNumber(
                          _number,
                        );
                        await PhoneUtils.makeCall(cleanNumber);
                      },
                    ),
                    _buildActionButton(
                      icon: Icons.message,
                      label: 'Message',
                      color: colors.accent,
                      onTap: _sendSMS,
                    ),
                    if (_hasWhatsApp) ...[
                      _buildActionButton(
                        icon: Icons.videocam,
                        label: 'Video',
                        color: Colors.teal,
                        onTap: _openWhatsAppVideo,
                      ),
                      _buildActionButton(
                        icon: Icons.call,
                        label: 'WA Call',
                        color: Colors.green.shade700,
                        onTap: _openWhatsAppCall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // Info sections
            _buildInfoSection('Mobile', _number, Icons.phone_android),
            if (_hasWhatsApp)
              _buildInfoSection(
                'WhatsApp',
                'Chat with $_name',
                Icons.chat_bubble_outline,
                onTap: () async {
                  final uri = Uri.parse(
                    'https://wa.me/${_number.replaceAll(RegExp(r'[^0-9]'), '')}',
                  );
                  if (await canLaunchUrl(uri))
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: color.withAlpha(20),
              shape: BoxShape.circle,
              border: Border.all(color: color.withAlpha(50)),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(
    String label,
    String value,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.inputBorder),
          ),
          child: Row(
            children: [
              Icon(icon, color: colors.accent, size: 22),
              const SizedBox(width: 18),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
