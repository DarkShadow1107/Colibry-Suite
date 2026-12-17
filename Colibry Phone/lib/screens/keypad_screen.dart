import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'edit_contact_screen.dart';
import '../services/phone_utils.dart';
import '../services/settings_service.dart';
import '../services/theme_colors.dart';
import '../widgets/neumorphic_button.dart';

class KeypadScreen extends StatefulWidget {
  final Function(String)? onCall;

  const KeypadScreen({super.key, this.onCall});

  @override
  State<KeypadScreen> createState() => _KeypadScreenState();
}

class _KeypadScreenState extends State<KeypadScreen> {
  String _phoneNumber = '';
  bool _placingCall = false;

  void _onDigitPress(String digit) {
    if (_phoneNumber.length < 15) {
      setState(() => _phoneNumber += digit);
    }
  }

  void _onBackspace() {
    if (_phoneNumber.isNotEmpty) {
      setState(
        () => _phoneNumber = _phoneNumber.substring(0, _phoneNumber.length - 1),
      );
    }
  }

  Future<void> _makeCall() async {
    final cleanNumber = PhoneUtils.cleanPhoneNumber(_phoneNumber);
    if (_placingCall || cleanNumber.isEmpty) return;
    _placingCall = true;
    try {
      final started = await PhoneUtils.makeCall(cleanNumber);
      if (!started && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not start the call. Check calling permissions.',
            ),
          ),
        );
      }
    } finally {
      _placingCall = false;
    }
  }

  Future<void> _sendMessage() async {
    if (_phoneNumber.isNotEmpty) await PhoneUtils.sendSms(_phoneNumber);
  }

  Future<void> _copyNumber() async {
    if (_phoneNumber.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: _phoneNumber));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Number copied'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 1),
          ),
        );
      }
    }
  }

  void _addContact() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder:
            (context) =>
                EditContactScreen(initialNumber: _phoneNumber, isNew: true),
      ),
    );
    if (result != null && result['name'] != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${result['name']} added'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pasteNumber() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    if (data?.text != null) {
      final clean = data!.text!.replaceAll(RegExp(r'[^0-9+*#]'), '');
      if (clean.isNotEmpty) {
        setState(
          () =>
              _phoneNumber = clean.length > 15 ? clean.substring(0, 15) : clean,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Stack(
      children: [
        Column(
          children: [
            // Number display
            Expanded(
              flex: 2,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: GestureDetector(
                    onLongPressStart:
                        (details) => _showContextMenu(details.globalPosition),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: colors.inputBorder),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 150),
                            transitionBuilder:
                                (child, animation) => FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: animation,
                                    child: child,
                                  ),
                                ),
                            child: Text(
                              _phoneNumber.isEmpty
                                  ? 'Enter number'
                                  : _formatPhoneNumber(_phoneNumber),
                              key: ValueKey(_phoneNumber),
                              style: TextStyle(
                                fontSize: _phoneNumber.isEmpty ? 18 : 32,
                                fontWeight:
                                    _phoneNumber.isEmpty
                                        ? FontWeight.w400
                                        : FontWeight.w300,
                                letterSpacing: _phoneNumber.isEmpty ? 0 : 2,
                                color:
                                    _phoneNumber.isEmpty
                                        ? colors.textHint
                                        : colors.textPrimary,
                              ),
                            ),
                          ),
                          if (_phoneNumber.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _buildQuickAction(
                                    icon: Icons.person_add_outlined,
                                    label: 'Add contact',
                                    onTap: _addContact,
                                  ),
                                  const SizedBox(width: 24),
                                  _buildQuickAction(
                                    icon: Icons.message_outlined,
                                    label: 'Message',
                                    onTap: _sendMessage,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Keypad
            Expanded(
              flex: 5,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 20,
                    childAspectRatio: 1.1,
                    children: [
                      _buildKey('1', '', speedDial: '1'),
                      _buildKey('2', 'ABC', speedDial: '2'),
                      _buildKey('3', 'DEF', speedDial: '3'),
                      _buildKey('4', 'GHI', speedDial: '4'),
                      _buildKey('5', 'JKL', speedDial: '5'),
                      _buildKey('6', 'MNO', speedDial: '6'),
                      _buildKey('7', 'PQRS', speedDial: '7'),
                      _buildKey('8', 'TUV', speedDial: '8'),
                      _buildKey('9', 'WXYZ', speedDial: '9'),
                      _buildKey('*', ''),
                      _buildKey('0', '+', isLongPressPlus: true),
                      _buildKey('#', ''),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 130),
          ],
        ),
        // Call button + backspace
        Positioned(
          left: 0,
          right: 0,
          bottom: 110,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Row(
              children: [
                const Expanded(child: SizedBox()),
                Expanded(
                  child: Center(
                    child: NeumorphicButton(
                      isCircle: true,
                      color: colors.success,
                      onTap: _makeCall,
                      child: const SizedBox(
                        width: 76,
                        height: 76,
                        child: Icon(Icons.call, color: Colors.white, size: 36),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: AnimatedOpacity(
                      opacity: _phoneNumber.isNotEmpty ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: NeumorphicButton(
                        borderRadius: 20,
                        color: colors.surfaceAlt,
                        onTap: _onBackspace,
                        onLongPress: () => setState(() => _phoneNumber = ''),
                        child: SizedBox(
                          width: 50,
                          height: 50,
                          child: Icon(
                            Icons.backspace_rounded,
                            size: 22,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatPhoneNumber(String number) {
    if (number.length <= 3) return number;
    if (number.length <= 6) {
      return '${number.substring(0, 3)} ${number.substring(3)}';
    }
    if (number.length <= 10) {
      return '${number.substring(0, 3)} ${number.substring(3, 6)} ${number.substring(6)}';
    }
    return '${number.substring(0, 3)} ${number.substring(3, 6)} ${number.substring(6, 10)} ${number.substring(10)}';
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: colors.accent,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  void _showContextMenu(Offset globalPosition) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    await showMenu(
      context: context,
      position: RelativeRect.fromRect(
        globalPosition & const Size(40, 40),
        Offset.zero & overlay.size,
      ),
      items: [
        if (_phoneNumber.isNotEmpty)
          const PopupMenuItem(
            value: 'copy',
            child: Row(
              children: [
                Icon(Icons.copy, size: 20),
                SizedBox(width: 12),
                Text('Copy'),
              ],
            ),
          ),
        const PopupMenuItem(
          value: 'paste',
          child: Row(
            children: [
              Icon(Icons.paste, size: 20),
              SizedBox(width: 12),
              Text('Paste'),
            ],
          ),
        ),
      ],
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ).then((value) {
      if (value == 'copy') _copyNumber();
      if (value == 'paste') _pasteNumber();
    });
  }

  Widget _buildKey(
    String number,
    String letters, {
    String? speedDial,
    bool isLongPressPlus = false,
  }) {
    final colors = context.colors;

    return NeumorphicButton(
      isCircle: true,
      color: colors.surface,
      onTap: () => _onDigitPress(number),
      onLongPress:
          isLongPressPlus
              ? () => _onDigitPress('+')
              : speedDial != null
              ? () => _callSpeedDial(speedDial)
              : null,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              number,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w400,
                color: colors.textPrimary,
              ),
            ),
            if (letters.isNotEmpty)
              Text(
                letters,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: colors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _callSpeedDial(String key) async {
    final contact =
        key == '1'
            ? const {'name': 'Voicemail', 'number': '123'}
            : settingsService.getSpeedDial(key);
    if (contact == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Speed dial $key is not set'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final name = contact['name']!;
    final number = contact['number']!;
    final started = await PhoneUtils.makeCall(number);
    if (mounted && !started) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not call $name'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
