import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'contact_detail_screen.dart';
import 'edit_contact_screen.dart';
import '../widgets/swipe_action_widget.dart';
import '../services/phone_utils.dart';
import '../services/data_cache.dart';
import '../services/permission_helper.dart';
import '../services/theme_colors.dart';

class ContactsScreen extends StatefulWidget {
  final Function(String)? onCall;

  const ContactsScreen({super.key, this.onCall});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen>
    with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> contacts = [];
  bool _isLoading = true;
  bool _permissionDenied = false;
  bool _hasError = false;
  String _searchQuery = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    if (mounted)
      setState(() {
        _isLoading = true;
      });
    try {
      if (!await PermissionHelper.hasContactsPermission()) {
        if (mounted) {
          setState(() {
            contacts = const [];
            _isLoading = false;
            _permissionDenied = true;
          });
        }
        return;
      }
      await dataCache.loadContacts();
      if (mounted) {
        setState(() {
          contacts = dataCache.contacts;
          _isLoading = false;
          _permissionDenied = contacts.isEmpty && !dataCache.contactsLoaded;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  List<Map<String, dynamic>> get filteredContacts {
    var list = List<Map<String, dynamic>>.from(contacts);
    if (_searchQuery.isNotEmpty) {
      list =
          list.where((c) {
            final name = (c['name'] as String).toLowerCase();
            final number = c['number'] as String;
            final query = _searchQuery.toLowerCase();
            return name.contains(query) || number.contains(query);
          }).toList();
    }
    list.sort((a, b) {
      if (a['favorite'] == true && b['favorite'] != true) return -1;
      if (b['favorite'] == true && a['favorite'] != true) return 1;
      return (a['name'] as String).compareTo(b['name'] as String);
    });
    return list;
  }

  Future<void> _sendMessage(String number) async {
    await PhoneUtils.sendSms(number);
  }

  void _addNewContact() async {
    if (!await PermissionHelper.hasContactsPermission() &&
        !await PermissionHelper.requestContactsPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contacts permission is required to add a contact'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      PageRouteBuilder(
        pageBuilder:
            (context, animation, secondaryAnimation) =>
                const EditContactScreen(isNew: true),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 200),
      ),
    );

    if (result != null && result['name'] != null) {
      await dataCache.refreshContacts();
      if (mounted) setState(() => contacts = dataCache.contacts);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final favorites =
        filteredContacts.where((c) => c['favorite'] == true).toList();
    final otherContacts =
        filteredContacts.where((c) => c['favorite'] != true).toList();

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Search contacts',
                    hintStyle: TextStyle(color: context.colors.textHint),
                    prefixIcon: Icon(
                      Icons.search,
                      size: 22,
                      color: context.colors.textSecondary,
                    ),
                    filled: true,
                    fillColor: context.colors.inputFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: context.colors.inputBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: context.colors.inputBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: context.colors.accent),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: _addNewContact,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: context.colors.accentDim,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: context.colors.accent.withAlpha(40),
                    ),
                  ),
                  child: Icon(
                    Icons.person_add,
                    color: context.colors.accent,
                    size: 24,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child:
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _permissionDenied
                  ? _buildPermissionDenied()
                  : _hasError
                  ? _buildError()
                  : filteredContacts.isEmpty
                  ? _buildEmpty()
                  : ListView(
                    padding: const EdgeInsets.only(bottom: 100),
                    children: [
                      if (favorites.isNotEmpty && _searchQuery.isEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 24,
                            top: 8,
                            bottom: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.star,
                                size: 16,
                                color: context.colors.favorite,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'FAVORITES',
                                style: TextStyle(
                                  color: context.colors.favorite,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...favorites.asMap().entries.map(
                          (entry) => _buildContactTile(
                            context,
                            entry.value,
                            entry.key,
                            isFavorite: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (otherContacts.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 24,
                            top: 8,
                            bottom: 12,
                          ),
                          child: Text(
                            'ALL CONTACTS',
                            style: TextStyle(
                              color: context.colors.textSecondary,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        ...otherContacts.asMap().entries.map(
                          (entry) => _buildContactTile(
                            context,
                            entry.value,
                            entry.key + favorites.length,
                          ),
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _buildPermissionDenied() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.contacts_outlined,
            size: 64,
            color: context.colors.textHint,
          ),
          const SizedBox(height: 16),
          Text(
            'Contacts permission required',
            style: TextStyle(color: context.colors.textSecondary, fontSize: 16),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              final granted =
                  await PermissionHelper.requestContactsPermission();
              if (!granted) await openAppSettings();
              await _loadContacts();
            },
            icon: const Icon(Icons.contacts),
            label: const Text('Grant Access'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              setState(() {
                _isLoading = true;
                _permissionDenied = false;
              });
              _loadContacts();
            },
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: context.colors.destructive.withAlpha(120),
          ),
          const SizedBox(height: 16),
          Text(
            'Error loading contacts',
            style: TextStyle(color: context.colors.textSecondary, fontSize: 16),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _isLoading = true;
                _hasError = false;
              });
              _loadContacts();
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.person_off_outlined,
            size: 64,
            color: context.colors.textHint,
          ),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isEmpty
                ? 'No contacts found'
                : 'No results for "$_searchQuery"',
            style: TextStyle(color: context.colors.textHint),
          ),
        ],
      ),
    );
  }

  Widget _buildContactTile(
    BuildContext context,
    Map<String, dynamic> contact,
    int index, {
    bool isFavorite = false,
  }) {
    final name = contact['name'] as String;
    final number = contact['number'] as String;
    final color = contact['color'] as Color;

    void makeCall() async {
      final cleanNumber = PhoneUtils.cleanPhoneNumber(number);
      await PhoneUtils.makeCall(cleanNumber);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SwipeActionWidget(
        borderRadius: 28,
        onCall: makeCall,
        onMessage: () => _sendMessage(number),
        child: Container(
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: context.colors.divider),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withAlpha(35),
                borderRadius: BorderRadius.circular(14),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child:
                    contact['photo'] is Uint8List
                        ? Image.memory(
                          contact['photo'],
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        )
                        : Center(
                          child: Text(
                            name.isNotEmpty ? name[0] : '?',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
              ),
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isFavorite)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      Icons.star,
                      size: 16,
                      color: context.colors.favorite,
                    ),
                  ),
              ],
            ),
            subtitle: Text(
              number,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: makeCall,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: context.colors.success.withAlpha(20),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.call,
                      color: context.colors.success,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _sendMessage(number),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: context.colors.accent.withAlpha(20),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.message,
                      color: context.colors.accent,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder:
                      (context, animation, secondaryAnimation) =>
                          ContactDetailScreen(
                            name: name,
                            number: number,
                            avatarColor: color,
                            contactPhoto:
                                contact['photo'] is Uint8List
                                    ? contact['photo'] as Uint8List
                                    : null,
                            contactId: contact['id'] as String?,
                            isFavorite: contact['favorite'] == true,
                          ),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          FadeTransition(opacity: animation, child: child),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
