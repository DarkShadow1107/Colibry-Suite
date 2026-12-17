import 'package:flutter/material.dart';
import 'dart:ui';
import '../services/theme_colors.dart';
import '../services/settings_service.dart';

class SpeedDialScreen extends StatefulWidget {
  const SpeedDialScreen({super.key});

  @override
  State<SpeedDialScreen> createState() => _SpeedDialScreenState();
}

class _SpeedDialScreenState extends State<SpeedDialScreen> {
  Map<String, Map<String, dynamic>?> _speedDials = {};

  @override
  void initState() {
    super.initState();
    final stored = settingsService.getSpeedDials();
    _speedDials = {
      for (final key in SettingsService.speedDialKeys)
        key:
            stored[key] == null
                ? null
                : <String, dynamic>{
                  ...stored[key]!,
                  'color': _colorForKey(key),
                },
    };
  }

  Color _colorForKey(String key) {
    const colors = [Colors.pink, Colors.purple, Colors.blue, Colors.teal];
    final index = int.tryParse(key);
    return colors[((index ?? 2) - 2) % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text('Speed Dial', style: TextStyle(color: colors.textPrimary)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding: const EdgeInsets.all(8),
                color: colors.glassOverlay,
                child: Icon(
                  Icons.arrow_back,
                  size: 20,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors.glassBgStart, colors.glassBgEnd],
              ),
            ),
          ),
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withAlpha(20),
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withAlpha(30),
                    blurRadius: 100,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.orbSecondary,
                boxShadow: [
                  BoxShadow(
                    color: colors.orbSecondary,
                    blurRadius: 100,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(color: Colors.transparent),
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: colors.accent.withAlpha(20),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.accent.withAlpha(40)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: colors.accent),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              'Long press a dial key (2-9) on the keypad to quickly call the assigned contact.',
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _buildSpeedDialTile(context, '1', {
                  'name': 'Voicemail',
                  'number': '123',
                  'color': Colors.orange,
                }, isFixed: true),
                const SizedBox(height: 12),
                ..._speedDials.entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildSpeedDialTile(context, entry.key, entry.value),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeedDialTile(
    BuildContext context,
    String key,
    Map<String, dynamic>? contact, {
    bool isFixed = false,
  }) {
    final colors = context.colors;
    final hasContact = contact != null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          decoration: BoxDecoration(
            color: colors.glassSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.glassBorder),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 8,
            ),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color:
                    hasContact
                        ? (contact['color'] as Color).withAlpha(30)
                        : colors.inputFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color:
                      hasContact
                          ? (contact['color'] as Color).withAlpha(60)
                          : colors.divider,
                ),
              ),
              child: Center(
                child: Text(
                  key,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color:
                        hasContact
                            ? contact['color'] as Color
                            : colors.textHint,
                  ),
                ),
              ),
            ),
            title: Text(
              hasContact ? contact['name'] as String : 'Not set',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: hasContact ? colors.textPrimary : colors.textHint,
              ),
            ),
            subtitle:
                hasContact
                    ? Text(
                      contact['number'] as String,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    )
                    : Text(
                      'Tap to assign',
                      style: TextStyle(fontSize: 12, color: colors.textHint),
                    ),
            trailing:
                isFixed
                    ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withAlpha(30),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Fixed',
                        style: TextStyle(fontSize: 11, color: Colors.orange),
                      ),
                    )
                    : hasContact
                    ? IconButton(
                      icon: Icon(Icons.close, size: 20, color: colors.textHint),
                      onPressed: () async {
                        setState(() {
                          _speedDials[key] = null;
                        });
                        await settingsService.clearSpeedDial(key);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Speed dial $key cleared'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    )
                    : Icon(Icons.add, size: 20, color: colors.textHint),
            onTap: isFixed ? null : () => _showContactPicker(context, key),
          ),
        ),
      ),
    );
  }

  void _showContactPicker(BuildContext context, String key) {
    final colors = context.colors;
    final contacts = [
      {'name': 'Alice Johnson', 'number': '123456789', 'color': Colors.blue},
      {'name': 'Bob Smith', 'number': '987654321', 'color': Colors.purple},
      {'name': 'Mom', 'number': '999888777', 'color': Colors.pink},
      {'name': 'Work', 'number': '555123456', 'color': Colors.blue},
      {'name': 'Pizza Hut', 'number': '444987654', 'color': Colors.red},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder:
          (context) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: MediaQuery.of(context).size.height * 0.6,
                decoration: BoxDecoration(
                  color: colors.overlay,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.textHint,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Assign to key $key',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.builder(
                        itemCount: contacts.length,
                        itemBuilder: (context, index) {
                          final contact = contacts[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: (contact['color'] as Color)
                                  .withAlpha(40),
                              child: Text(
                                (contact['name'] as String)[0],
                                style: TextStyle(
                                  color: contact['color'] as Color,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              contact['name'] as String,
                              style: TextStyle(color: colors.textPrimary),
                            ),
                            subtitle: Text(
                              contact['number'] as String,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.textSecondary,
                              ),
                            ),
                            onTap: () async {
                              final selected = <String, dynamic>{
                                ...contact,
                                'color': _colorForKey(key),
                              };
                              setState(() => _speedDials[key] = selected);
                              await settingsService.setSpeedDial(
                                key: key,
                                name: selected['name'] as String,
                                number: selected['number'] as String,
                              );
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${contact['name']} assigned to key $key',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}
