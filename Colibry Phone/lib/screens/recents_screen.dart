import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'contact_detail_screen.dart';
import '../widgets/swipe_action_widget.dart';
import '../services/data_cache.dart';
import '../services/phone_utils.dart';
import '../services/theme_colors.dart';
import '../services/permission_helper.dart';

class RecentsScreen extends StatefulWidget {
  final ValueNotifier<int>? refreshTrigger;
  const RecentsScreen({super.key, this.refreshTrigger});

  @override
  State<RecentsScreen> createState() => _RecentsScreenState();
}

class _RecentsScreenState extends State<RecentsScreen>
    with AutomaticKeepAliveClientMixin {
  bool _isLoading = true;
  bool _permissionDenied = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadCallLogs();
    widget.refreshTrigger?.addListener(_onRefreshTrigger);
  }

  @override
  void didUpdateWidget(covariant RecentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      oldWidget.refreshTrigger?.removeListener(_onRefreshTrigger);
      widget.refreshTrigger?.addListener(_onRefreshTrigger);
    }
  }

  @override
  void dispose() {
    widget.refreshTrigger?.removeListener(_onRefreshTrigger);
    super.dispose();
  }

  void _onRefreshTrigger() {
    _delayedRefresh();
  }

  Future<void> _delayedRefresh() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    await _refreshCallLogs();
  }

  Future<void> _refreshCallLogs() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      await dataCache.refreshCallLogs();
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadCallLogs() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      if (!await PermissionHelper.hasCallLogPermission()) {
        if (mounted) {
          setState(() {
            _permissionDenied = true;
            _isLoading = false;
          });
        }
        return;
      }
      _permissionDenied = false;
      await dataCache.loadCallLogs();
      if (mounted) setState(() => _isLoading = false);
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _makeCall(
    String name,
    String number,
    Color color, {
    Uint8List? photo,
  }) async {
    final cleanNumber = PhoneUtils.cleanPhoneNumber(number);
    await PhoneUtils.makeCall(cleanNumber);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = context.colors;

    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: colors.accent));
    }

    if (_permissionDenied) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_outlined, size: 64, color: colors.textHint),
            const SizedBox(height: 16),
            Text(
              'Call log permission required',
              style: TextStyle(color: colors.textSecondary),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () async {
                await PermissionHelper.requestCallLogPermission();
                await _loadCallLogs();
              },
              icon: const Icon(Icons.history),
              label: const Text('Grant Access'),
            ),
          ],
        ),
      );
    }

    final groupedLogs = dataCache.groupedByContactAndDate;

    if (groupedLogs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_toggle_off, size: 64, color: colors.textHint),
            const SizedBox(height: 16),
            Text(
              'No recent calls',
              style: TextStyle(color: colors.textSecondary),
            ),
            const SizedBox(height: 24),
            Text(
              'Calls will appear automatically',
              style: TextStyle(color: colors.textHint, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final dateKeys = groupedLogs.keys.toList();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
      itemCount: dateKeys.length,
      itemBuilder: (context, dateIndex) {
        final dateKey = dateKeys[dateIndex];
        final contactGroups = groupedLogs[dateKey]!;
        final contactKeys = contactGroups.keys.toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 16, bottom: 8),
              child: Text(
                dateKey,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            ...contactKeys.map((contactKey) {
              final logs = contactGroups[contactKey]!;
              return _buildContactGroup(context, contactKey, logs, colors);
            }),
          ],
        );
      },
    );
  }

  Widget _buildContactGroup(
    BuildContext context,
    String contactName,
    List<Map<String, dynamic>> logs,
    AppSemanticColors colors,
  ) {
    if (logs.isEmpty) return const SizedBox.shrink();

    final latestLog = logs.first;
    final color = latestLog['color'] as Color;
    final number = latestLog['number'] as String;
    final isGrouped = logs.length > 1;

    // Look up contact photo from dataCache
    final contact = dataCache.findContact(number);
    final Uint8List? photo = contact?['photo'] as Uint8List?;
    final contactColor = contact?['color'] as Color? ?? color;

    void goToDetails() {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder:
              (context, animation, secondaryAnimation) => ContactDetailScreen(
                name: contactName,
                number: number,
                avatarColor: contactColor,
                contactPhoto: photo,
                contactId: contact?['id'] as String?,
              ),
          transitionDuration: const Duration(milliseconds: 100),
          transitionsBuilder:
              (context, animation, secondaryAnimation, child) =>
                  SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(1, 0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                    child: child,
                  ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SwipeActionWidget(
        onCall:
            () => _makeCall(contactName, number, contactColor, photo: photo),
        onMessage: () => PhoneUtils.sendSms(number),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.divider),
          ),
          child:
              isGrouped
                  ? ExpansionTile(
                    shape: const RoundedRectangleBorder(side: BorderSide.none),
                    collapsedShape: const RoundedRectangleBorder(
                      side: BorderSide.none,
                    ),
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: _buildAvatar(
                      contactName,
                      contactColor,
                      photo: photo,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            contactName,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color:
                                  latestLog['status'] == 'missed'
                                      ? colors.destructive
                                      : colors.textPrimary,
                              fontSize: 15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.inputFill,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${logs.length}',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Row(
                      children: [
                        _getStatusIcon(latestLog['status'], colors),
                        const SizedBox(width: 4),
                        Text(
                          latestLog['time'],
                          style: TextStyle(
                            color: colors.textHint,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    trailing: Icon(
                      Icons.keyboard_arrow_down,
                      color: colors.textHint,
                    ),
                    children:
                        logs
                            .map(
                              (log) => _buildSubCallItem(context, log, colors),
                            )
                            .toList(),
                  )
                  : ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: _buildAvatar(
                      contactName,
                      contactColor,
                      photo: photo,
                    ),
                    title: Text(
                      contactName,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color:
                            latestLog['status'] == 'missed'
                                ? colors.destructive
                                : colors.textPrimary,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Row(
                      children: [
                        _getStatusIcon(latestLog['status'], colors),
                        const SizedBox(width: 4),
                        Text(
                          latestLog['time'],
                          style: TextStyle(
                            color: colors.textHint,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap:
                              () => _makeCall(
                                contactName,
                                number,
                                contactColor,
                                photo: photo,
                              ),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: colors.success.withAlpha(20),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.call,
                              color: colors.success,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: goToDetails,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: colors.accent.withAlpha(20),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.info_outline,
                              color: colors.accent,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    onTap: goToDetails,
                  ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String name, Color color, {Uint8List? photo}) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withAlpha(35),
        borderRadius: BorderRadius.circular(14),
        image:
            photo != null
                ? DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover)
                : null,
      ),
      child:
          photo == null
              ? ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              )
              : null,
    );
  }

  Widget _buildSubCallItem(
    BuildContext context,
    Map<String, dynamic> log,
    AppSemanticColors colors,
  ) {
    final isMissed = log['status'] == 'missed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 8),
      child: Row(
        children: [
          _getStatusIcon(log['status'], colors),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log['time'],
                  style: TextStyle(fontSize: 13, color: colors.textPrimary),
                ),
                if (log['duration'] != null)
                  Text(
                    log['duration'],
                    style: TextStyle(fontSize: 11, color: colors.textHint),
                  ),
              ],
            ),
          ),
          if (isMissed)
            Text(
              'Missed',
              style: TextStyle(
                fontSize: 11,
                color: colors.destructive,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }

  Widget _getStatusIcon(String status, AppSemanticColors colors) {
    switch (status) {
      case 'missed':
        return Icon(Icons.call_missed, size: 14, color: colors.destructive);
      case 'outgoing':
        return Icon(Icons.call_made, size: 14, color: colors.success);
      case 'incoming':
        return Icon(Icons.call_received, size: 14, color: colors.accent);
      default:
        return Icon(Icons.call, size: 14, color: colors.textSecondary);
    }
  }
}
