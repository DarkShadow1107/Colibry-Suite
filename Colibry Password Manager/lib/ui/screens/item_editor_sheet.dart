import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../../models/vault_item.dart';
import '../../providers/vault_controller.dart';
import '../widgets/vault_ui.dart';

class ItemEditorSheet extends StatefulWidget {
  final VaultItem? item;

  const ItemEditorSheet({super.key, this.item});

  @override
  State<ItemEditorSheet> createState() => _ItemEditorSheetState();
}

class _ItemEditorSheetState extends State<ItemEditorSheet> {
  late VaultItemType _type;
  late final TextEditingController _title;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _website;
  late final TextEditingController _notes;
  late final TextEditingController _cardNumber;
  late final TextEditingController _cardholder;
  late final TextEditingController _expiry;
  late final TextEditingController _securityCode;
  bool _obscurePassword = true;
  bool _obscureCode = true;
  bool _favorite = false;
  String _folder = 'Personal';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _type = item?.type ?? VaultItemType.login;
    _title = TextEditingController(text: item?.title ?? '');
    _username = TextEditingController(text: item?.username ?? '');
    _password = TextEditingController(text: item?.password ?? '');
    _website = TextEditingController(text: item?.website ?? '');
    _notes = TextEditingController(text: item?.notes ?? '');
    _cardNumber = TextEditingController(text: item?.cardNumber ?? '');
    _cardholder = TextEditingController(text: item?.cardholder ?? '');
    _expiry = TextEditingController(text: item?.expiry ?? '');
    _securityCode = TextEditingController(text: item?.securityCode ?? '');
    _favorite = item?.favorite ?? false;
    _folder = item?.folder ?? 'Personal';
  }

  @override
  void dispose() {
    _title.dispose();
    _username.dispose();
    _password.dispose();
    _website.dispose();
    _notes.dispose();
    _cardNumber.dispose();
    _cardholder.dispose();
    _expiry.dispose();
    _securityCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final isLogin = _type == VaultItemType.login;
    final isCard = _type == VaultItemType.card;
    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(
            top: BorderSide(color: theme.secondary.withValues(alpha: 0.25)),
          ),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    widget.item == null ? 'New vault item' : 'Edit item',
                    style: GlassTextStyles.titleMedium.copyWith(fontSize: 23),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Keep the fields you need. Everything is encrypted together when you save.',
                style: GlassTextStyles.bodySmall,
              ),
              const SizedBox(height: 18),
              _TypePicker(
                type: _type,
                onChanged: (value) => setState(() => _type = value),
              ),
              const SizedBox(height: 16),
              _field(
                _title,
                'Name',
                prefix: vaultItemIcon(_type),
                autofocus: true,
              ),
              const SizedBox(height: 11),
              if (isLogin) ...[
                _field(
                  _username,
                  'Username or email',
                  prefix: LucideIcons.atSign,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 11),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _field(
                        _password,
                        'Password',
                        prefix: LucideIcons.keyRound,
                        obscure: _obscurePassword,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _EditorIconButton(
                      icon: _obscurePassword
                          ? LucideIcons.eye
                          : LucideIcons.eyeOff,
                      onTap: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    const SizedBox(width: 5),
                    _EditorIconButton(
                      icon: LucideIcons.sparkles,
                      onTap: _openGenerator,
                      accent: true,
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                _field(
                  _website,
                  'Website (optional)',
                  prefix: LucideIcons.globe,
                  keyboardType: TextInputType.url,
                ),
              ],
              if (isCard) ...[
                _field(
                  _cardholder,
                  'Cardholder name',
                  prefix: LucideIcons.user,
                ),
                const SizedBox(height: 11),
                _field(
                  _cardNumber,
                  'Card number',
                  prefix: LucideIcons.creditCard,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        _expiry,
                        'Expiry',
                        prefix: LucideIcons.calendar,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        _securityCode,
                        'CVC',
                        prefix: LucideIcons.shield,
                        obscure: _obscureCode,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 4),
                    _EditorIconButton(
                      icon: _obscureCode ? LucideIcons.eye : LucideIcons.eyeOff,
                      onTap: () => setState(() => _obscureCode = !_obscureCode),
                    ),
                  ],
                ),
              ],
              if (_type == VaultItemType.identity) ...[
                _field(
                  _username,
                  'Email or identifier',
                  prefix: LucideIcons.atSign,
                ),
              ],
              const SizedBox(height: 11),
              _field(
                _notes,
                'Secure notes (optional)',
                prefix: LucideIcons.fileText,
                maxLines: 4,
              ),
              const SizedBox(height: 13),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _folder,
                      decoration: const InputDecoration(
                        labelText: 'Folder',
                        prefixIcon: Icon(LucideIcons.folder, size: 18),
                      ),
                      items: const ['Personal', 'Work', 'Finance', 'Travel']
                          .map(
                            (folder) => DropdownMenuItem(
                              value: folder,
                              child: Text(folder),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setState(() => _folder = value ?? 'Personal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _EditorIconButton(
                    icon: _favorite ? LucideIcons.star : LucideIcons.star,
                    onTap: () => setState(() => _favorite = !_favorite),
                    accent: _favorite,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              AccentButton(
                label: _isSaving
                    ? 'Saving securely…'
                    : widget.item == null
                    ? 'Save to vault'
                    : 'Save changes',
                icon: _isSaving ? LucideIcons.loader : LucideIcons.check,
                onPressed: _isSaving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required IconData prefix,
    bool obscure = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    bool autofocus = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      maxLines: obscure ? 1 : maxLines,
      autofocus: autofocus,
      keyboardType: keyboardType,
      style: GlassTextStyles.bodyMedium.copyWith(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(prefix, size: 18),
      ),
    );
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(zenithSnackBar('Give this item a name first.'));
      return;
    }
    setState(() => _isSaving = true);
    final now = DateTime.now();
    final current = widget.item;
    final item = VaultItem(
      id: current?.id ?? 'item-${now.microsecondsSinceEpoch}',
      type: _type,
      title: _title.text.trim(),
      username: _username.text.trim(),
      password: _password.text,
      website: _website.text.trim(),
      notes: _notes.text.trim(),
      folder: _folder,
      cardNumber: _cardNumber.text.trim(),
      cardholder: _cardholder.text.trim(),
      expiry: _expiry.text.trim(),
      securityCode: _securityCode.text.trim(),
      favorite: _favorite,
      createdAt: current?.createdAt ?? now,
      updatedAt: now,
      lastUsedAt: current?.lastUsedAt,
    );
    final vault = context.read<VaultController>();
    if (current == null) {
      await vault.addItem(item);
    } else {
      await vault.updateItem(item);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _openGenerator() async {
    final generated = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const PasswordGeneratorSheet(),
    );
    if (generated != null) {
      _password.text = generated;
      setState(() => _obscurePassword = false);
    }
  }
}

class _TypePicker extends StatelessWidget {
  final VaultItemType type;
  final ValueChanged<VaultItemType> onChanged;

  const _TypePicker({required this.type, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: VaultItemType.values.map((value) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TagPill(
              label: value.label,
              icon: vaultItemIcon(value),
              selected: value == type,
              onTap: () => onChanged(value),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _EditorIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool accent;

  const _EditorIconButton({
    required this.icon,
    required this.onTap,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final color = accent ? theme.secondary : GlassColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: IconButton.filledTonal(
        onPressed: onTap,
        icon: Icon(icon, size: 17, color: color),
        style: IconButton.styleFrom(
          backgroundColor: accent
              ? theme.secondary.withValues(alpha: 0.13)
              : GlassColors.glassWhite,
        ),
      ),
    );
  }
}

class ItemDetailSheet extends StatefulWidget {
  final VaultItem item;
  final VoidCallback onEdit;

  const ItemDetailSheet({super.key, required this.item, required this.onEdit});

  @override
  State<ItemDetailSheet> createState() => _ItemDetailSheetState();
}

class _ItemDetailSheetState extends State<ItemDetailSheet> {
  bool _showPassword = false;
  bool _showCode = false;
  bool _showNotes = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final vault = context.watch<VaultController>();
    final item = widget.item;
    final passwordRevealed = !vault.privacyMode || _showPassword;
    final codeRevealed = !vault.privacyMode || _showCode;
    final notesRevealed = !vault.privacyMode || _showNotes;
    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: theme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      vaultItemIcon(item.type),
                      color: theme.secondary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: GlassTextStyles.titleMedium.copyWith(
                            fontSize: 22,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.type.label} · ${item.folder}',
                          style: GlassTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: widget.onEdit,
                    icon: const Icon(LucideIcons.edit, size: 18),
                  ),
                  IconButton(
                    onPressed: () => _deleteItem(context),
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 18,
                      color: theme.tertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 19),
              if (item.type == VaultItemType.login) ...[
                _SecretRow(
                  label: 'Username',
                  value: item.username,
                  icon: LucideIcons.atSign,
                  onCopy: () => _copy(context, item.username),
                ),
                const SizedBox(height: 9),
                _SecretRow(
                  label: 'Password',
                  value: passwordRevealed
                      ? item.password
                      : maskSecret(item.password),
                  icon: LucideIcons.keyRound,
                  onCopy: () => _copy(context, item.password),
                  onToggle: vault.privacyMode
                      ? () => setState(() => _showPassword = !_showPassword)
                      : null,
                  isRevealed: passwordRevealed,
                ),
                if (item.website.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  _SecretRow(
                    label: 'Website',
                    value: item.website,
                    icon: LucideIcons.globe,
                    onCopy: () => _copy(context, item.website),
                    isLink: true,
                  ),
                ],
              ],
              if (item.type == VaultItemType.card) ...[
                _SecretRow(
                  label: 'Card number',
                  value: passwordRevealed
                      ? item.cardNumber
                      : maskSecret(item.cardNumber),
                  icon: LucideIcons.creditCard,
                  onCopy: () => _copy(context, item.cardNumber),
                  onToggle: vault.privacyMode
                      ? () => setState(() => _showPassword = !_showPassword)
                      : null,
                  isRevealed: passwordRevealed,
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: _SecretRow(
                        label: 'Expiry',
                        value: item.expiry,
                        icon: LucideIcons.calendar,
                        onCopy: () => _copy(context, item.expiry),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _SecretRow(
                        label: 'CVC',
                        value: codeRevealed
                            ? item.securityCode
                            : maskSecret(item.securityCode),
                        icon: LucideIcons.shield,
                        onCopy: () => _copy(context, item.securityCode),
                        onToggle: vault.privacyMode
                            ? () => setState(() => _showCode = !_showCode)
                            : null,
                        isRevealed: codeRevealed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                _SecretRow(
                  label: 'Cardholder',
                  value: item.cardholder,
                  icon: LucideIcons.user,
                  onCopy: () => _copy(context, item.cardholder),
                ),
              ],
              if (item.type == VaultItemType.identity)
                _SecretRow(
                  label: 'Identifier',
                  value: item.username,
                  icon: LucideIcons.user,
                  onCopy: () => _copy(context, item.username),
                ),
              if (item.notes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Eyebrow('secure note'),
                const SizedBox(height: 7),
                VaultPanel(
                  padding: const EdgeInsets.all(14),
                  radius: 15,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          notesRevealed ? item.notes : maskSecret(item.notes),
                          style: GlassTextStyles.bodyMedium.copyWith(
                            height: 1.45,
                          ),
                        ),
                      ),
                      if (vault.privacyMode)
                        IconButton(
                          onPressed: () =>
                              setState(() => _showNotes = !_showNotes),
                          icon: Icon(
                            _showNotes ? LucideIcons.eyeOff : LucideIcons.eye,
                            size: 16,
                            color: GlassColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(
                    LucideIcons.clock3,
                    size: 14,
                    color: GlassColors.textMuted,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Updated ${_relativeDate(item.updatedAt)}',
                    style: GlassTextStyles.bodySmall,
                  ),
                  const Spacer(),
                  QuietButton(
                    label: 'Copy is cleared in 30s',
                    icon: LucideIcons.timer,
                    onPressed: () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String value) async {
    if (value.isEmpty) return;
    await context.read<VaultController>().copySecret(value);
    if (context.mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(zenithSnackBar('Copied. Clipboard clears in 30 seconds.'));
  }

  Future<void> _deleteItem(BuildContext context) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete item?'),
        content: Text(
          '“${widget.item.title}” will be removed from this vault.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete == true && context.mounted) {
      await context.read<VaultController>().deleteItem(widget.item.id);
      if (context.mounted) Navigator.pop(context);
    }
  }

  String _relativeDate(DateTime date) {
    final days = DateTime.now().difference(date).inDays;
    if (days <= 0) return 'today';
    if (days == 1) return 'yesterday';
    return '$days days ago';
  }
}

class _SecretRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onCopy;
  final VoidCallback? onToggle;
  final bool isRevealed;
  final bool isLink;

  const _SecretRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.onCopy,
    this.onToggle,
    this.isRevealed = false,
    this.isLink = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return VaultPanel(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      radius: 15,
      child: Row(
        children: [
          Icon(icon, size: 16, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isEmpty ? '—' : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: isLink ? theme.secondary : Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (onToggle != null)
            IconButton(
              onPressed: onToggle,
              icon: Icon(
                isRevealed ? LucideIcons.eyeOff : LucideIcons.eye,
                size: 16,
                color: GlassColors.textMuted,
              ),
            ),
          IconButton(
            onPressed: onCopy,
            icon: const Icon(
              LucideIcons.copy,
              size: 16,
              color: GlassColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class PasswordGeneratorSheet extends StatefulWidget {
  const PasswordGeneratorSheet({super.key});

  @override
  State<PasswordGeneratorSheet> createState() => _PasswordGeneratorSheetState();
}

class _PasswordGeneratorSheetState extends State<PasswordGeneratorSheet> {
  int _length = 20;
  late String _password;

  @override
  void initState() {
    super.initState();
    _password = VaultController.generatePassword(length: _length);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Icon(LucideIcons.sparkles, size: 19, color: theme.secondary),
                const SizedBox(width: 9),
                Text(
                  'PASSWORD GENERATOR',
                  style: GlassTextStyles.labelLarge.copyWith(
                    color: theme.secondary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 15),
            VaultPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              radius: 16,
              borderColor: theme.secondary.withValues(alpha: 0.28),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _password,
                      style: GlassTextStyles.bodyLarge.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () async {
                      await context.read<VaultController>().copySecret(
                        _password,
                      );
                      if (context.mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          zenithSnackBar(
                            'Generated password copied for 30 seconds.',
                          ),
                        );
                    },
                    icon: Icon(
                      LucideIcons.copy,
                      size: 17,
                      color: theme.secondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 17),
            Row(
              children: [
                Text('Length', style: GlassTextStyles.bodyMedium),
                const Spacer(),
                Text(
                  '$_length characters',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: theme.secondary,
                  ),
                ),
              ],
            ),
            Slider(
              value: _length.toDouble(),
              min: 12,
              max: 40,
              divisions: 28,
              activeColor: theme.secondary,
              onChanged: (value) => setState(() {
                _length = value.round();
                _password = VaultController.generatePassword(length: _length);
              }),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Icon(
                  LucideIcons.shieldCheck,
                  size: 15,
                  color: Colors.greenAccent,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Generated with a cryptographically secure random source.',
                    style: GlassTextStyles.bodySmall,
                  ),
                ),
                QuietButton(
                  label: 'Refresh',
                  icon: LucideIcons.refreshCw,
                  onPressed: () => setState(
                    () => _password = VaultController.generatePassword(
                      length: _length,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AccentButton(
              label: 'Use this password',
              icon: LucideIcons.check,
              onPressed: () => Navigator.pop(context, _password),
            ),
          ],
        ),
      ),
    );
  }
}
