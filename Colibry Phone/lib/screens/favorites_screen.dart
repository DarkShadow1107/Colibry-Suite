import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'contact_detail_screen.dart';
import '../widgets/swipe_action_widget.dart';
import '../services/data_cache.dart';
import '../services/phone_utils.dart';
import '../services/theme_colors.dart';
import '../services/permission_helper.dart';

class FavoritesScreen extends StatefulWidget {
  final Function(String)? onCall;

  const FavoritesScreen({super.key, this.onCall});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> _favorites = [];
  bool _isLoading = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  Future<void> _refreshFavorites() async {
    try {
      if (!await PermissionHelper.hasContactsPermission()) {
        if (mounted) setState(() => _favorites = []);
        return;
      }
      await dataCache.loadContacts();
      if (mounted) {
        setState(() {
          _favorites = dataCache.favoriteContacts;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadFavorites() async {
    await _refreshFavorites();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _makeCall(String number, String name, Color color) async {
    final cleanNumber = PhoneUtils.cleanPhoneNumber(number);
    await PhoneUtils.makeCall(cleanNumber);
  }

  Future<void> _sendMessage(String number) async {
    await PhoneUtils.sendSms(number);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Row(
            children: [
              Icon(Icons.star, size: 20, color: context.colors.favorite),
              const SizedBox(width: 8),
              Text(
                'FAVORITES',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  letterSpacing: 1.2,
                  color: context.colors.favorite,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child:
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _favorites.isEmpty
                  ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.star_outline,
                          size: 64,
                          color: context.colors.textHint,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No favorites yet',
                          style: TextStyle(color: context.colors.textHint),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add favorites from Contacts',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.colors.textHint,
                          ),
                        ),
                      ],
                    ),
                  )
                  : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 100),
                    itemCount: _favorites.length,
                    itemBuilder: (context, index) {
                      final contact = _favorites[index];
                      final name = contact['name'] as String;
                      final number = contact['number'] as String;
                      final color = contact['color'] as Color;

                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: SwipeActionWidget(
                          onCall: () => _makeCall(number, name, color),
                          onMessage: () => _sendMessage(number),
                          child: Container(
                            decoration: BoxDecoration(
                              color: context.colors.surface,
                              borderRadius: BorderRadius.circular(16),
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
                                              name.isNotEmpty
                                                  ? name[0].toUpperCase()
                                                  : '?',
                                              style: TextStyle(
                                                color: color,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18,
                                              ),
                                            ),
                                          ),
                                ),
                              ),
                              title: Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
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
                                    onTap: () => _makeCall(number, name, color),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: context.colors.success.withAlpha(
                                          20,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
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
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        PageRouteBuilder(
                                          pageBuilder:
                                              (
                                                context,
                                                animation,
                                                secondaryAnimation,
                                              ) => ContactDetailScreen(
                                                name: name,
                                                number: number,
                                                avatarColor: color,
                                                contactPhoto:
                                                    contact['photo']
                                                            is Uint8List
                                                        ? contact['photo']
                                                            as Uint8List
                                                        : null,
                                                contactId:
                                                    contact['id'] as String?,
                                                isFavorite: true,
                                              ),
                                          transitionsBuilder:
                                              (
                                                context,
                                                animation,
                                                secondaryAnimation,
                                                child,
                                              ) => FadeTransition(
                                                opacity: animation,
                                                child: child,
                                              ),
                                        ),
                                      ).then((_) => _loadFavorites());
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: context.colors.accent.withAlpha(
                                          20,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.info_outline,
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
                                        (
                                          context,
                                          animation,
                                          secondaryAnimation,
                                        ) => ContactDetailScreen(
                                          name: name,
                                          number: number,
                                          avatarColor: color,
                                          contactPhoto:
                                              contact['photo'] is Uint8List
                                                  ? contact['photo']
                                                      as Uint8List
                                                  : null,
                                          contactId: contact['id'] as String?,
                                          isFavorite: true,
                                        ),
                                    transitionsBuilder:
                                        (
                                          context,
                                          animation,
                                          secondaryAnimation,
                                          child,
                                        ) => FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        ),
                                  ),
                                ).then((_) => _loadFavorites());
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}
