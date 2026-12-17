import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:call_log/call_log.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

/// Singleton cache service for contacts and call logs
/// Prevents reloading data every time screens are opened
class DataCacheService {
  static final DataCacheService _instance = DataCacheService._internal();
  factory DataCacheService() => _instance;
  DataCacheService._internal();

  // Cached data
  List<Map<String, dynamic>> _contacts = [];
  List<Map<String, dynamic>> _callLogs = [];
  Map<String, List<Map<String, dynamic>>> _groupedCallLogs = {};

  bool _contactsLoaded = false;
  bool _callLogsLoaded = false;
  Future<List<Map<String, dynamic>>>? _contactsLoad;
  Future<List<Map<String, dynamic>>>? _callLogsLoad;
  int _cacheGeneration = 0;

  // Getters
  List<Map<String, dynamic>> get contacts => List.unmodifiable(_contacts);
  List<Map<String, dynamic>> get callLogs => List.unmodifiable(_callLogs);
  Map<String, List<Map<String, dynamic>>> get groupedCallLogs =>
      Map.unmodifiable({
        for (final entry in _groupedCallLogs.entries)
          entry.key: List.unmodifiable(entry.value),
      });
  bool get contactsLoaded => _contactsLoaded;
  bool get callLogsLoaded => _callLogsLoaded;

  /// Load contacts if not already loaded
  Future<List<Map<String, dynamic>>> loadContacts({bool forceReload = false}) {
    if (_contactsLoaded && !forceReload) {
      return Future.value(_contacts);
    }

    final inFlight = _contactsLoad;
    if (inFlight != null) {
      return inFlight;
    }

    final generation = _cacheGeneration;
    final operation = _loadContactsFromDevice(generation);
    _contactsLoad = operation;
    return operation.whenComplete(() {
      if (identical(_contactsLoad, operation)) _contactsLoad = null;
    });
  }

  Future<List<Map<String, dynamic>>> _loadContactsFromDevice(
    int generation,
  ) async {
    if (!await Permission.contacts.isGranted) {
      if (generation == _cacheGeneration) {
        _contacts = [];
        _contactsLoaded = false;
      }
      return _contacts;
    }

    try {
      final deviceContacts = await FlutterContacts.getContacts(
        withProperties: true,
        withThumbnail: true,
      );

      final List<Map<String, dynamic>> loadedContacts = [];
      int count = 0;

      for (var contact in deviceContacts) {
        if (count >= 500) break;
        if (contact.phones.isNotEmpty) {
          final phone = contact.phones.first.number;
          loadedContacts.add({
            'id': contact.id,
            'name':
                contact.displayName.isNotEmpty
                    ? contact.displayName
                    : 'Unknown',
            'number': _cleanPhoneNumber(phone),
            'displayNumber': phone,
            'color':
                Colors.primaries[loadedContacts.length %
                    Colors.primaries.length],
            'favorite': contact.isStarred,
            'photo': contact.thumbnail,
          });
          count++;
        }
      }

      if (generation == _cacheGeneration) {
        _contacts = loadedContacts;
        _contactsLoaded = true;
      }
      debugPrint('DataCache: Loaded ${_contacts.length} contacts');
    } catch (e) {
      debugPrint('DataCache: Error loading contacts: $e');
    }

    return _contacts;
  }

  /// Load call logs if not already loaded
  Future<List<Map<String, dynamic>>> loadCallLogs({bool forceReload = false}) {
    if (_callLogsLoaded && !forceReload) {
      return Future.value(_callLogs);
    }

    final inFlight = _callLogsLoad;
    if (inFlight != null) {
      return inFlight;
    }

    final generation = _cacheGeneration;
    final operation = _loadCallLogsFromDevice(generation);
    _callLogsLoad = operation;
    return operation.whenComplete(() {
      if (identical(_callLogsLoad, operation)) _callLogsLoad = null;
    });
  }

  Future<List<Map<String, dynamic>>> _loadCallLogsFromDevice(
    int generation,
  ) async {
    if (!await Permission.phone.isGranted) {
      if (generation == _cacheGeneration) {
        _callLogs = [];
        _groupedCallLogs = {};
        _callLogsLoaded = false;
      }
      return _callLogs;
    }

    try {
      final Iterable<CallLogEntry> entries = await CallLog.get();
      final List<Map<String, dynamic>> logs = [];

      for (var entry in entries.take(200)) {
        final String name = entry.name ?? entry.number ?? 'Unknown';
        final String number = entry.number ?? '';
        final DateTime date = DateTime.fromMillisecondsSinceEpoch(
          entry.timestamp ?? 0,
        );

        String status = 'incoming';
        if (entry.callType == CallType.outgoing) status = 'outgoing';
        if (entry.callType == CallType.missed) status = 'missed';
        if (entry.callType == CallType.rejected) status = 'missed';

        logs.add({
          'name': name,
          'number': number,
          'date': date,
          'time': _formatDate(date),
          'status': status,
          'color': Colors.primaries[logs.length % Colors.primaries.length],
          'duration':
              entry.duration != null ? _formatDuration(entry.duration!) : null,
        });
      }

      if (generation == _cacheGeneration) {
        _callLogs = logs;
        _groupedCallLogs = _groupCallLogs(logs);
        _callLogsLoaded = true;
      }
      debugPrint('DataCache: Loaded ${_callLogs.length} call logs');
    } catch (e) {
      debugPrint('DataCache: Error loading call logs: $e');
    }

    return _callLogs;
  }

  /// Group call logs by date and contact
  Map<String, List<Map<String, dynamic>>> _groupCallLogs(
    List<Map<String, dynamic>> logs,
  ) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};

    for (var log in logs) {
      final date = log['date'] as DateTime;
      final dateKey = _getDateKey(date);

      if (!grouped.containsKey(dateKey)) {
        grouped[dateKey] = [];
      }
      grouped[dateKey]!.add(log);
    }

    return grouped;
  }

  String _getDateKey(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly == today) {
      return 'Today';
    } else if (dateOnly == yesterday) {
      return 'Yesterday';
    } else if (now.difference(date).inDays < 7) {
      return DateFormat('EEEE').format(date); // Day name
    } else {
      return DateFormat('MMM d, yyyy').format(date);
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly == today) {
      return DateFormat('HH:mm').format(date);
    } else if (now.difference(date).inDays < 7) {
      return DateFormat('EEE HH:mm').format(date);
    } else {
      return DateFormat('MMM d').format(date);
    }
  }

  String _formatDuration(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    if (mins > 0) {
      return '${mins}m ${secs}s';
    }
    return '${secs}s';
  }

  String _cleanPhoneNumber(String rawNumber) {
    if (rawNumber.startsWith('+')) {
      return '+${rawNumber.substring(1).replaceAll(RegExp(r'[^0-9]'), '')}';
    }
    return rawNumber.replaceAll(RegExp(r'[^0-9]'), '');
  }

  /// Find contact by phone number - returns name or null
  String? findContactName(String phoneNumber) {
    final cleanNumber = _cleanPhoneNumber(phoneNumber);
    final lastDigits =
        cleanNumber.length >= 8
            ? cleanNumber.substring(cleanNumber.length - 8)
            : cleanNumber;

    for (var contact in _contacts) {
      final contactNumber = contact['number'] as String;
      final contactLastDigits =
          contactNumber.length >= 8
              ? contactNumber.substring(contactNumber.length - 8)
              : contactNumber;

      if (contactLastDigits == lastDigits || contactNumber == cleanNumber) {
        return contact['name'] as String?;
      }
    }
    return null;
  }

  /// Find contact color by phone number
  Color? findContactColor(String phoneNumber) {
    final cleanNumber = _cleanPhoneNumber(phoneNumber);
    final lastDigits =
        cleanNumber.length >= 8
            ? cleanNumber.substring(cleanNumber.length - 8)
            : cleanNumber;

    for (var contact in _contacts) {
      final contactNumber = contact['number'] as String;
      final contactLastDigits =
          contactNumber.length >= 8
              ? contactNumber.substring(contactNumber.length - 8)
              : contactNumber;

      if (contactLastDigits == lastDigits || contactNumber == cleanNumber) {
        return contact['color'] as Color?;
      }
    }
    return null;
  }

  /// Get full contact info by phone number
  Map<String, dynamic>? findContact(String phoneNumber) {
    final cleanNumber = _cleanPhoneNumber(phoneNumber);
    final lastDigits =
        cleanNumber.length >= 8
            ? cleanNumber.substring(cleanNumber.length - 8)
            : cleanNumber;

    for (var contact in _contacts) {
      final contactNumber = contact['number'] as String;
      final contactLastDigits =
          contactNumber.length >= 8
              ? contactNumber.substring(contactNumber.length - 8)
              : contactNumber;

      if (contactLastDigits == lastDigits || contactNumber == cleanNumber) {
        return contact;
      }
    }
    return null;
  }

  /// Group call logs by contact (shows multiple calls under same contact)
  Map<String, Map<String, List<Map<String, dynamic>>>>
  get groupedByContactAndDate {
    final Map<String, Map<String, List<Map<String, dynamic>>>> result = {};

    for (var dateKey in _groupedCallLogs.keys) {
      final dateLogs = _groupedCallLogs[dateKey]!;
      final Map<String, List<Map<String, dynamic>>> contactGroups = {};

      for (var log in dateLogs) {
        final number = log['number'] as String;
        // Use contact name if available, otherwise use number
        final contactKey = findContactName(number) ?? number;

        if (!contactGroups.containsKey(contactKey)) {
          contactGroups[contactKey] = [];
        }
        contactGroups[contactKey]!.add(log);
      }

      result[dateKey] = contactGroups;
    }

    return result;
  }

  /// Refresh contacts
  Future<void> refreshContacts() async {
    await loadContacts(forceReload: true);
  }

  /// Refresh call logs
  Future<void> refreshCallLogs() async {
    await loadCallLogs(forceReload: true);
  }

  /// Toggle favorite status for a contact
  Future<bool> toggleFavorite(String contactId, bool isFavorite) async {
    try {
      // Get the full contact
      final contact = await FlutterContacts.getContact(contactId);
      if (contact == null) {
        debugPrint('DataCache: Contact not found: $contactId');
        return false;
      }

      // Update starred status
      contact.isStarred = isFavorite;

      // Save the contact
      await contact.update();

      debugPrint('DataCache: Toggled favorite for $contactId to $isFavorite');

      // Reload contacts
      await refreshContacts();

      return true;
    } catch (e) {
      debugPrint('DataCache: Error toggling favorite: $e');
      return false;
    }
  }

  /// Get favorite contacts
  List<Map<String, dynamic>> get favoriteContacts {
    return _contacts.where((contact) => contact['favorite'] == true).toList();
  }

  /// Clear all cached data
  void clearCache() {
    _cacheGeneration++;
    _contacts = [];
    _callLogs = [];
    _groupedCallLogs = {};
    _contactsLoaded = false;
    _callLogsLoaded = false;
  }
}

// Global instance
final dataCache = DataCacheService();
