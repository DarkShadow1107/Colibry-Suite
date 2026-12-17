import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:image_picker/image_picker.dart';
import '../services/theme_colors.dart';
import '../services/permission_helper.dart';

class EditContactScreen extends StatefulWidget {
  final String? initialName;
  final String? initialNumber;
  final String? initialEmail;
  final String? contactId;
  final bool isNew;

  const EditContactScreen({
    super.key,
    this.initialName,
    this.initialNumber,
    this.initialEmail,
    this.contactId,
    this.isNew = false,
  });

  @override
  State<EditContactScreen> createState() => _EditContactScreenState();
}

class _EditContactScreenState extends State<EditContactScreen> {
  late TextEditingController _nameController;
  late TextEditingController _numberController;
  late TextEditingController _emailController;
  late TextEditingController _companyController;
  late TextEditingController _notesController;
  Uint8List? _photoBytes;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _numberController = TextEditingController(text: widget.initialNumber ?? '');
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
    _companyController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _emailController.dispose();
    _companyController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      if (mounted) setState(() => _photoBytes = bytes);
    }
  }

  Future<void> _saveContact() async {
    if (_nameController.text.isEmpty || _numberController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Name and number are required'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      if (!await PermissionHelper.hasContactsPermission() &&
          !await PermissionHelper.requestContactsPermission()) {
        throw StateError('Contacts permission is required.');
      }

      String? savedContactId = widget.contactId;
      if (widget.isNew) {
        // Insert new contact
        final contact =
            Contact()
              ..name.first = _nameController.text
              ..phones = [Phone(_numberController.text)]
              ..emails =
                  _emailController.text.isNotEmpty
                      ? [Email(_emailController.text)]
                      : []
              ..photo = _photoBytes;
        final inserted = await FlutterContacts.insertContact(contact);
        savedContactId = inserted.id;
        if (inserted.id.isEmpty) {
          throw StateError('The contact could not be created.');
        }
      } else if (widget.contactId != null) {
        // Update existing contact
        final contact = await FlutterContacts.getContact(
          widget.contactId!,
          withProperties: true,
        );
        if (contact == null) {
          throw StateError('The contact could not be found.');
        }
        contact.name.first = _nameController.text;
        if (contact.phones.isNotEmpty) {
          contact.phones.first.number = _numberController.text;
        } else {
          contact.phones = [Phone(_numberController.text)];
        }
        if (_emailController.text.isNotEmpty) {
          if (contact.emails.isNotEmpty) {
            contact.emails.first.address = _emailController.text;
          } else {
            contact.emails = [Email(_emailController.text)];
          }
        }
        if (_photoBytes != null) contact.photo = _photoBytes;
        await contact.update();
      } else {
        throw StateError('The contact ID is unavailable.');
      }

      if (mounted) {
        Navigator.pop(context, {
          'name': _nameController.text,
          'number': _numberController.text,
          'email': _emailController.text,
          'photo': _photoBytes,
          'id': savedContactId,
        });
      }
    } catch (e) {
      debugPrint('EditContactScreen: Error saving contact: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving contact: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _confirmDelete() {
    final colors = context.colors;
    showDialog(
      context: context,
      builder:
          (context) => BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: AlertDialog(
              backgroundColor: colors.overlay,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              title: const Text('Delete Contact?'),
              content: const Text('This action cannot be undone.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    if (widget.contactId != null) {
                      try {
                        final contact = await FlutterContacts.getContact(
                          widget.contactId!,
                        );
                        if (contact != null) await contact.delete();
                      } catch (e) {
                        debugPrint('Error deleting contact: $e');
                      }
                    }
                    if (context.mounted)
                      Navigator.pop(context, {'deleted': true});
                  },
                  child: Text(
                    'Delete',
                    style: TextStyle(color: colors.destructive),
                  ),
                ),
              ],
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
        title: Text(widget.isNew ? 'New Contact' : 'Edit Contact'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          _isSaving
              ? const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
              : TextButton(
                onPressed: _saveContact,
                child: Text(
                  'Save',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: colors.accent,
                    fontSize: 16,
                  ),
                ),
              ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Avatar with photo picker
            GestureDetector(
              onTap: _pickPhoto,
              child: Stack(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: colors.accent.withAlpha(30),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.accent.withAlpha(60),
                        width: 2,
                      ),
                      image:
                          _photoBytes != null
                              ? DecorationImage(
                                image: MemoryImage(_photoBytes!),
                                fit: BoxFit.cover,
                              )
                              : null,
                    ),
                    child:
                        _photoBytes == null
                            ? Center(
                              child:
                                  _nameController.text.isNotEmpty
                                      ? Text(
                                        _nameController.text[0].toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 48,
                                          color: colors.accent,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      )
                                      : Icon(
                                        Icons.person,
                                        size: 48,
                                        color: colors.accent.withAlpha(120),
                                      ),
                            )
                            : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.scaffold, width: 3),
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _pickPhoto,
              child: Text(
                _photoBytes != null ? 'Change photo' : 'Add photo',
                style: TextStyle(color: colors.accent),
              ),
            ),
            const SizedBox(height: 24),

            _buildTextField(
              controller: _nameController,
              label: 'Name',
              icon: Icons.person_outline,
              onChanged: (value) => setState(() {}),
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _numberController,
              label: 'Phone',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _emailController,
              label: 'Email',
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _companyController,
              label: 'Company',
              icon: Icons.business_outlined,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _notesController,
              label: 'Notes',
              icon: Icons.note_outlined,
              maxLines: 3,
            ),

            if (!widget.isNew) ...[
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _confirmDelete,
                  icon: Icon(Icons.delete_outline, color: colors.destructive),
                  label: Text(
                    'Delete Contact',
                    style: TextStyle(color: colors.destructive, fontSize: 16),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: colors.destructive.withAlpha(60)),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    void Function(String)? onChanged,
  }) {
    final colors = context.colors;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: colors.textSecondary),
        prefixIcon: Icon(icon, color: colors.textSecondary),
        filled: true,
        fillColor: colors.inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.accent, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
      ),
    );
  }
}
