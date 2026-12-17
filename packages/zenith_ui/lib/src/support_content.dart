import 'package:flutter/material.dart';

import 'app_metadata.dart';

/// The visual identity used by the shared support and legal renderer.
class ZenithSupportTheme {
  final String name;
  final Color accent;
  final Color accentSecondary;
  final Color background;
  final Color surface;

  const ZenithSupportTheme({
    required this.name,
    required this.accent,
    required this.accentSecondary,
    required this.background,
    required this.surface,
  });
}

/// A short help entry shown under one of the four support sections.
class ZenithSupportItem {
  final String title;
  final String body;

  const ZenithSupportItem(this.title, this.body);
}

/// A named group of app-specific help entries.
class ZenithSupportSection {
  final String title;
  final List<ZenithSupportItem> items;

  const ZenithSupportSection({required this.title, required this.items});
}

/// Facts used to render an app's privacy document.
class ZenithPrivacyData {
  final String overview;
  final List<String> localData;
  final List<String> permissions;
  final String userChoices;

  const ZenithPrivacyData({
    required this.overview,
    required this.localData,
    required this.permissions,
    required this.userChoices,
  });
}

/// One app-specific section in the terms document.
class ZenithLegalSection {
  final String title;
  final String body;

  const ZenithLegalSection(this.title, this.body);
}

/// Copy for the terms document, kept separate from help content.
class ZenithTermsContent {
  final String overview;
  final List<ZenithLegalSection> sections;

  const ZenithTermsContent({required this.overview, required this.sections});
}

/// Identifies the legal text currently displayed to the user.
class ZenithLegalRevision {
  final String revision;
  final String effectiveDate;

  const ZenithLegalRevision({
    required this.revision,
    required this.effectiveDate,
  });
}

class ZenithMailTemplate {
  final String subject;
  final String body;

  const ZenithMailTemplate({required this.subject, required this.body});
}

enum ZenithSupportMailTopic { feedback, bug, feature }

/// Subjects and starter bodies for the three contact actions.
class ZenithMailContent {
  final String email;
  final ZenithMailTemplate feedback;
  final ZenithMailTemplate bug;
  final ZenithMailTemplate feature;

  const ZenithMailContent({
    this.email = 'support@zenith.app',
    required this.feedback,
    required this.bug,
    required this.feature,
  });

  ZenithMailTemplate templateFor(ZenithSupportMailTopic topic) {
    return switch (topic) {
      ZenithSupportMailTopic.feedback => feedback,
      ZenithSupportMailTopic.bug => bug,
      ZenithSupportMailTopic.feature => feature,
    };
  }
}

/// Complete support, privacy, and terms content for one included app.
class ZenithSupportProfile {
  final String id;
  final String displayName;
  final String version;
  final ZenithSupportTheme theme;
  final List<String> capabilities;
  final List<String> networkServices;
  final ZenithPrivacyData privacy;
  final ZenithTermsContent terms;
  final ZenithLegalRevision legalRevision;
  final List<ZenithSupportSection> sections;
  final ZenithMailContent mail;

  const ZenithSupportProfile({
    required this.id,
    required this.displayName,
    this.version = '0.95 Beta',
    required this.theme,
    required this.capabilities,
    required this.networkServices,
    required this.privacy,
    required this.terms,
    required this.legalRevision,
    required this.sections,
    required this.mail,
  });

  String get supportEmail => mail.email;

  String get displayVersion => version;

  ZenithSupportSection get gettingStarted => sections[0];

  ZenithSupportSection get featuresAndTips => sections[1];

  ZenithSupportSection get troubleshooting => sections[2];

  ZenithSupportSection get contactUs => sections[3];

  ZenithMailTemplate mailTemplate(ZenithSupportMailTopic topic) =>
      mail.templateFor(topic);

  Uri mailUri({required ZenithSupportMailTopic topic, String message = ''}) {
    final template = mailTemplate(topic);
    final details = message.trim();
    final body = [
      template.body,
      if (details.isNotEmpty) 'Description:\n$details',
      '',
      'App: $displayName',
      'Version: $displayVersion',
    ].join('\n');
    return Uri(
      scheme: 'mailto',
      path: supportEmail,
      queryParameters: <String, String>{
        'subject': template.subject,
        'body': body,
      },
    );
  }

  /// Converts legacy metadata into the new shape during a staged migration.
  factory ZenithSupportProfile.fromMetadata(ZenithAppMetadata metadata) {
    final network = metadata.networkServices.isEmpty
        ? const <String>[
            'No app-specific network service was listed in the legacy metadata.',
          ]
        : metadata.networkServices;
    final permissions = metadata.permissions.isEmpty
        ? const <String>[
            'No special app permission was listed in the legacy metadata.',
          ]
        : metadata.permissions;
    return ZenithSupportProfile(
      id: 'legacy-${metadata.appName.toLowerCase().replaceAll(' ', '-')}',
      displayName: metadata.appName,
      version: metadata.displayVersion,
      theme: const ZenithSupportTheme(
        name: 'Legacy Zenith',
        accent: Color(0xFF00E5FF),
        accentSecondary: Color(0xFF8A2BE2),
        background: Color(0xFF07050E),
        surface: Color(0xFF100D1F),
      ),
      capabilities: const <String>[
        'The app features listed in its existing metadata.',
      ],
      networkServices: network,
      privacy: ZenithPrivacyData(
        overview: metadata.dataSummary,
        localData: <String>[metadata.dataSummary],
        permissions: permissions,
        userChoices:
            'Review permissions in system settings, remove app content from inside the app when available, or uninstall it.',
      ),
      terms: ZenithTermsContent(
        overview:
            '${metadata.appName} is provided as ${metadata.displayVersion}.',
        sections: <ZenithLegalSection>[
          const ZenithLegalSection(
            'Using the app',
            'Use the app with content, accounts, files, messages, or media that you are authorized to access.',
          ),
          ZenithLegalSection('External services', network.join(' ')),
        ],
      ),
      legalRevision: const ZenithLegalRevision(
        revision: 'legacy',
        effectiveDate: 'Shown from migrated app metadata',
      ),
      sections: <ZenithSupportSection>[
        const ZenithSupportSection(
          title: 'Getting Started',
          items: <ZenithSupportItem>[
            ZenithSupportItem(
              'Start with the main screen',
              'Open the primary feature and follow the labels shown by the app.',
            ),
          ],
        ),
        const ZenithSupportSection(
          title: 'Features & Tips',
          items: <ZenithSupportItem>[
            ZenithSupportItem(
              'Check settings',
              'The app settings contain display, data, and permission choices that can change how a feature behaves.',
            ),
          ],
        ),
        const ZenithSupportSection(
          title: 'Troubleshooting',
          items: <ZenithSupportItem>[
            ZenithSupportItem(
              'Check access first',
              'If a feature is unavailable, check its operating-system permission and try again.',
            ),
          ],
        ),
        const ZenithSupportSection(
          title: 'Contact Us',
          items: <ZenithSupportItem>[
            ZenithSupportItem(
              'Include useful detail',
              'Tell us what you expected, what happened, and the steps that reproduce it.',
            ),
          ],
        ),
      ],
      mail: ZenithMailContent(
        email: metadata.supportEmail,
        feedback: ZenithMailTemplate(
          subject: '[${metadata.appName}] Feedback',
          body: 'What would you like to tell us?\n',
        ),
        bug: ZenithMailTemplate(
          subject: '[${metadata.appName}] Bug report',
          body: 'Steps to reproduce:\n\nWhat happened:\n',
        ),
        feature: ZenithMailTemplate(
          subject: '[${metadata.appName}] Feature request',
          body: 'I would like to suggest:\n',
        ),
      ),
    );
  }
}

class ZenithSupportProfiles {
  ZenithSupportProfiles._();

  static const _revision = ZenithLegalRevision(
    revision: '2026.08',
    effectiveDate: 'August 8, 2026',
  );

  static const calendar = ZenithSupportProfile(
    id: 'calendar',
    displayName: 'Calendar',
    theme: ZenithSupportTheme(
      name: 'Event Aurora',
      accent: Color(0xFF00E5FF),
      accentSecondary: Color(0xFF8A2BE2),
      background: Color(0xFF07050E),
      surface: Color(0xFF100D1F),
    ),
    capabilities: <String>[
      'Month, week, day, and agenda views',
      'Categorized events, recurring events, tasks, and search',
      'Local reminders and a home-screen widget snapshot',
    ],
    networkServices: <String>[
      'No calendar sync or Colibry-hosted calendar endpoint is implemented.',
      'Google Fonts may request font assets when a selected font is not cached.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Calendar does not require an account. Calendar content is kept in the app storage on this device.',
      localData: <String>[
        'Event titles, dates, notes, recurrence rules, categories, and task state',
        'Theme, time-format, holiday/display choices, selected dates, and the widget snapshot',
      ],
      permissions: <String>[
        'Notification permission is requested for event reminders.',
        'The widget reads the calendar snapshot written by the app; the app does not declare calendar-provider access.',
      ],
      userChoices:
          'Turn off notifications in Android settings, clear events from Calendar settings, or remove the app to delete its private storage. Android backups are controlled by the platform.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Calendar is a personal scheduling tool. It does not provide a cloud calendar or a guaranteed reminder service.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Your schedule',
          'You decide what event and task information to enter and are responsible for checking dates, time zones, recurrence choices, and the people with whom you share that information.',
        ),
        ZenithLegalSection(
          'Reminders and widgets',
          'Reminder delivery and widget refresh depend on notification permission, battery rules, launcher behavior, device time, and the operating system. Keep another reminder for time-critical events.',
        ),
        ZenithLegalSection(
          'Local storage',
          'The current build stores calendar content on the device. It does not promise synchronization, recovery after app-data removal, or compatibility with another calendar service.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Add the first event',
            'Use the add button, choose a date and time, then add a category or recurrence rule when the event repeats.',
          ),
          ZenithSupportItem(
            'Move around your schedule',
            'Switch between month, week, day, and agenda views. Tap an event to edit its details or task state.',
          ),
          ZenithSupportItem(
            'Turn on reminders',
            'Allow notifications when Android asks. A reminder can only appear while the device permits scheduled notifications.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use categories deliberately',
            'Work, personal, health, travel, and other categories make the agenda easier to scan without creating separate calendars.',
          ),
          ZenithSupportItem(
            'Repeat routine items',
            'Use recurrence for regular events, and use tasks when completion matters more than a meeting time.',
          ),
          ZenithSupportItem(
            'Pin the widget',
            'The home-screen widget shows the local snapshot of upcoming items. Refresh the app after changing an event if the launcher has not updated it.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'A reminder did not appear',
            'Check notification permission, exact-alarm or battery restrictions, the device time zone, and Do Not Disturb settings.',
          ),
          ZenithSupportItem(
            'The widget looks old',
            'Open Calendar once to write a fresh snapshot, then use the launcher refresh or remove and add the widget again.',
          ),
          ZenithSupportItem(
            'Events are missing',
            'Do not clear app data while investigating. Check the calendar clear action and whether the app was reinstalled or its private storage was removed.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Tell us about the schedule',
            'For a reminder issue, include the event time zone, recurrence choice, notification state, and whether the widget was involved. Do not send private event text unless necessary.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Calendar] Feedback',
        body: 'Calendar view or workflow I want to improve:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Calendar] Reminder or event issue',
        body:
            'View (month/week/day/agenda):\nReminder enabled: yes/no\nSteps to reproduce:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Calendar] Feature request',
        body: 'Calendar workflow I would like to add:\n',
      ),
    ),
  );

  static const calculator = ZenithSupportProfile(
    id: 'calculator',
    displayName: 'Calculator',
    theme: ZenithSupportTheme(
      name: 'Precision Neon',
      accent: Color(0xFF8A2BE2),
      accentSecondary: Color(0xFF00FFE0),
      background: Color(0xFF0F071D),
      surface: Color(0xFF160D25),
    ),
    capabilities: <String>[
      'Standard, scientific, programmer, equation, graph, statistics, matrix, complex, date, loan, tip, BMI, and age modes',
      'Calculation history and memory',
      'Unit conversion and optional live currency rates',
    ],
    networkServices: <String>[
      'Currency mode can request rates from open.er-api.com/v6/latest/{base}; the selected base currency is the only calculator input sent by that request.',
      'Google Fonts may request font assets when a selected font is not cached.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Arithmetic and scientific calculations run on the device. No account is needed to use the calculator.',
      localData: <String>[
        'Calculation history, memory value, selected mode, theme, and calculator preferences',
        'A short-lived currency-rate cache when currency conversion is used',
      ],
      permissions: <String>[
        'The Android build declares Internet access for the optional currency-rate request.',
        'The calculator does not request contacts, location, microphone, camera, or storage access for its core modes.',
      ],
      userChoices:
          'Clear history from the calculator UI, use the built-in fallback rates when offline, or clear app data to remove local preferences and cache.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Calculator provides calculations and estimates for personal use; displayed results should be checked before being used for a financial, health, or engineering decision.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Results and inputs',
          'You are responsible for the values, units, formulas, dates, and assumptions entered into a mode. Rounding and display precision can affect how a result is presented.',
        ),
        ZenithLegalSection(
          'Currency and estimates',
          'Currency rates are fetched from the configured public endpoint when requested and can be cached, unavailable, or out of date. Loan, BMI, tip, age, and similar modes are estimates, not professional advice.',
        ),
        ZenithLegalSection(
          'Availability',
          'The app may change its modes, data sources, or supported expressions as it develops. Keep an independent record of calculations that matter to you.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Choose a workspace',
            'Open the feature menu on mobile or use the sidebar on desktop to switch between standard, scientific, converter, and specialist modes.',
          ),
          ZenithSupportItem(
            'Review a result',
            'Use the history panel to revisit an expression. Memory controls are available in the standard calculator.',
          ),
          ZenithSupportItem(
            'Convert units or currency',
            'Select the converter mode, choose matching units, and tap refresh when you want a new currency-rate request.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use the right mode',
            'Programmer mode handles bases and bit logic, graph mode plots within a safe viewport, and matrix mode validates dimensions before operations.',
          ),
          ZenithSupportItem(
            'Keep currency context',
            'Check the base currency and the time of the rate before comparing values. Offline fallback rates are clearly a fallback, not a live quote.',
          ),
          ZenithSupportItem(
            'Save space on small screens',
            'The bottom feature bar opens the full mode list. Your selected mode and theme are restored from local settings.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Currency rates did not update',
            'Check connectivity and retry. The calculator falls back to bundled rates when the six-second request fails.',
          ),
          ZenithSupportItem(
            'A formula is rejected',
            'Confirm the active mode supports the operator and that parentheses, matrix dimensions, or graph bounds are valid for that mode.',
          ),
          ZenithSupportItem(
            'History is empty',
            'History is local to this app installation. Clearing app data or using the clear-history action removes it.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Make a calculation issue reproducible',
            'Include the mode, expression or unit pair, expected result, displayed result, and whether the issue was online currency conversion. Avoid sending sensitive numbers.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Calculator] Feedback',
        body: 'Calculator mode or workflow feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Calculator] Calculation issue',
        body:
            'Mode:\nExpression or unit pair:\nExpected result:\nDisplayed result:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Calculator] Feature request',
        body: 'Calculation mode or function I would like:\n',
      ),
    ),
  );

  static const clock = ZenithSupportProfile(
    id: 'clock',
    displayName: 'Clock',
    theme: ZenithSupportTheme(
      name: 'Time Signal',
      accent: Color(0xFFFFA500),
      accentSecondary: Color(0xFF00E5FF),
      background: Color(0xFF07050E),
      surface: Color(0xFF100D1F),
    ),
    capabilities: <String>[
      'Digital and analog clock faces',
      'Alarms, countdown timers, stopwatch laps, and world clock cities',
      'Custom alarm tone, vibration, time format, and clock-face preferences',
    ],
    networkServices: <String>[
      'No weather, account, or clock-data endpoint is implemented.',
      'Google Fonts may request font assets when a selected font is not cached; time-zone data comes from the device and platform libraries.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Clock is a local timekeeping utility with no account requirement. Alarm and display choices remain on the device.',
      localData: <String>[
        'Alarm definitions, labels, selected cities, timer presets, and stopwatch preferences',
        'Theme, clock face, time format, snooze duration, and vibration choices',
      ],
      permissions: <String>[
        'Notification permission is used for alarm alerts.',
        'Exact-alarm, full-screen alarm, vibration, and boot permissions support scheduled alarm behavior on Android.',
      ],
      userChoices:
          'Disable or delete alarms in the app, revoke notification or alarm access in Android settings, or clear app data to remove local settings.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Clock is a personal clock, alarm, timer, stopwatch, and world-clock utility. It is not an emergency or safety-critical timing system.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Alarm limitations',
          'Alarms and timers can be delayed, silenced, or prevented by notification permission, focus or Do Not Disturb modes, battery rules, device shutdown, time changes, or operating-system restrictions.',
        ),
        ZenithLegalSection(
          'Your timing choices',
          'Check alarm times, repeat rules, time zones, labels, and ringtone choices before relying on them. Use another reminder for an important deadline or wake-up.',
        ),
        ZenithLegalSection(
          'Platform behavior',
          'Notifications, exact alarms, time-zone data, and boot restoration are platform capabilities and may behave differently across devices or Android versions.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Set an alarm',
            'Open Alarms, choose a time, select repeat days if needed, and save. Grant notification access when prompted.',
          ),
          ZenithSupportItem(
            'Run a timer or stopwatch',
            'Use the Timer or Stopwatch tab. Laps are recorded while the stopwatch is active, and timer presets can be reused.',
          ),
          ZenithSupportItem(
            'Add a world city',
            'Open World Clock, search for a city, and add it to compare local times using the device time-zone database.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Make alarms easy to scan',
            'Use short labels and the clock-face setting to separate morning, work, and recurring alarms at a glance.',
          ),
          ZenithSupportItem(
            'Tune snooze and vibration',
            'Settings controls snooze duration and vibration independently, so a quiet timer and an urgent alarm can use different behavior.',
          ),
          ZenithSupportItem(
            'Use 24-hour time',
            'Turn on 24-hour format in Settings if you coordinate across cities or want to avoid AM/PM ambiguity.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'An alarm was missed',
            'Check notification permission, exact-alarm access, battery optimization, Do Not Disturb, ringtone volume, and the device time zone.',
          ),
          ZenithSupportItem(
            'An alarm vanished after restart',
            'Allow boot notification access and confirm the alarm is enabled. Some manufacturers stop scheduled work until the app is opened again.',
          ),
          ZenithSupportItem(
            'A city time looks wrong',
            'Verify the selected city and the device time-zone settings. World Clock does not fetch a separate time from a Colibry server.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Report a timing problem safely',
            'Include alarm repeat settings, Android version, notification and exact-alarm state, and whether the device was restarted. Do not rely on the app while we investigate an urgent alarm issue.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Clock] Feedback',
        body: 'Clock, timer, stopwatch, or world-clock feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Clock] Alarm issue',
        body:
            'Alarm time/repeat:\nNotification permission:\nExact-alarm access:\nWhat happened:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Clock] Feature request',
        body: 'Timekeeping feature I would like:\n',
      ),
    ),
  );

  static const files = ZenithSupportProfile(
    id: 'files',
    displayName: 'Files',
    theme: ZenithSupportTheme(
      name: 'Storage Grid',
      accent: Color(0xFF00A86B),
      accentSecondary: Color(0xFF00E5FF),
      background: Color(0xFF041812),
      surface: Color(0xFF08261E),
    ),
    capabilities: <String>[
      'Browse, search, sort, and inspect files and folders',
      'Copy, move, rename, delete, favorite, and share files',
      'Category views, storage analysis, archive extraction, and local previews',
    ],
    networkServices: <String>[
      'Files does not implement an upload or cloud-storage endpoint.',
      'Opening, sharing, or handing a file to another app uses Android intents; that receiving app may have its own network behavior.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Files works with files selected or discovered on this device. It does not send the files to a Colibry service.',
      localData: <String>[
        'File names, paths, sizes, timestamps, favorites, recent paths, and display preferences',
        'Temporary preview and storage-analysis data created while browsing',
      ],
      permissions: <String>[
        'Media and external-storage permissions are used to enumerate, open, modify, and share files on Android.',
        'Full storage access is a separate, more powerful Android setting and is only needed for broad folder access on supported versions.',
      ],
      userChoices:
          'Revoke storage access in Android settings, remove favorites and recent paths in the app, clear its cache, or uninstall it. File operations performed on shared storage may need to be undone manually.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Files is a local file-management tool. You remain responsible for the files you open, modify, delete, and share.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'File operations',
          'Check the destination and file name before moving, renaming, overwriting, or deleting. The app cannot restore a file that the operating system or another app has permanently removed.',
        ),
        ZenithLegalSection(
          'Access and sharing',
          'Use only files and folders you are authorized to access. When you choose Share or Open with, the selected operating-system app receives the file or URI and its own terms apply.',
        ),
        ZenithLegalSection(
          'Storage availability',
          'Previews, archive extraction, and file-type support depend on device storage, Android access rules, and the installed handler for that file type.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Grant the narrowest access',
            'Use the permission screen to grant the media or storage access needed for the folders you actually want to browse.',
          ),
          ZenithSupportItem(
            'Open a file',
            'Tap a folder to navigate, use Categories or Search to narrow the list, then tap a file for a preview or an installed app handler.',
          ),
          ZenithSupportItem(
            'Understand recent and favorite views',
            'Favorites and recent paths are app metadata; the underlying file remains wherever Android stores it.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use storage analysis before cleanup',
            'The storage screen groups sizes by category so you can inspect large areas before deleting anything.',
          ),
          ZenithSupportItem(
            'Preview without moving files',
            'Use the built-in image, video, PDF, and text previews when available; use Open with when a file needs a dedicated editor.',
          ),
          ZenithSupportItem(
            'Share one file at a time',
            'The system share sheet lets you choose the recipient app. Verify the target before confirming a share of a private file.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'A folder is empty',
            'Recheck the selected media/storage permission and whether Android granted selected items rather than full access. Then refresh the folder.',
          ),
          ZenithSupportItem(
            'Open with fails',
            'Install an app that handles the file MIME type, or use the built-in preview. Android may block a handler that cannot read the selected URI.',
          ),
          ZenithSupportItem(
            'A move or archive operation stops',
            'Check free space, destination access, and whether another app has the source open. Avoid repeating a partial operation until you inspect both folders.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Describe the path without sharing the file',
            'Include Android version, access mode, file type, operation, source and destination categories, and the error text. Do not attach private files unless you choose to.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Files] Feedback',
        body: 'File-management workflow feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Files] File access issue',
        body:
            'Android version:\nAccess granted:\nFile type:\nOperation and error:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Files] Feature request',
        body: 'File-management feature I would like:\n',
      ),
    ),
  );

  static const gallery = ZenithSupportProfile(
    id: 'gallery',
    displayName: 'Gallery',
    theme: ZenithSupportTheme(
      name: 'Lens Bloom',
      accent: Color(0xFFFF2E93),
      accentSecondary: Color(0xFF8A2BE2),
      background: Color(0xFF120216),
      surface: Color(0xFF1E0424),
    ),
    capabilities: <String>[
      'Timeline, albums, favorites, hidden items, and media search',
      'Image and video viewing with EXIF information and histogram details',
      'Cropping, filters, edits, sharing, and optional map links for embedded GPS data',
    ],
    networkServices: <String>[
      'The gallery has no media-upload or analytics endpoint.',
      'The map action opens a geo link in the maps app you choose; that app may request the map data from its own service.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Gallery indexes media already on the device and keeps its library metadata local. It does not upload the original photos or videos.',
      localData: <String>[
        'Media index, album/favorite/hidden state, edit choices, and gallery preferences',
        'EXIF values, including GPS coordinates when present, while displaying media information',
      ],
      permissions: <String>[
        'Android media permissions are used to enumerate images and videos; selected-photo access is supported on newer Android versions.',
        'ACCESS_MEDIA_LOCATION and optional full storage access allow the related EXIF or folder views when granted.',
      ],
      userChoices:
          'Revoke media access, clear the gallery cache from Storage settings, remove app data, or uninstall. Sharing and map actions are explicit choices that hand data to another app.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Gallery displays and edits media you control. It does not claim ownership of your photos or videos.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Your media',
          'You are responsible for having the right to view, edit, delete, and share the media on your device. Review the destination before sharing or saving an edit.',
        ),
        ZenithLegalSection(
          'Permissions and edits',
          'Gallery features depend on Android media access. Edits and delete actions can affect files on shared storage; keep a backup of important originals before changing them.',
        ),
        ZenithLegalSection(
          'External apps',
          'The system share sheet and map app are selected by you. Their handling of a file or coordinate is outside the gallery and follows their own terms.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Allow library access',
            'Grant selected-photo access for a limited library or full media access when you want Gallery to index all available photos and videos.',
          ),
          ZenithSupportItem(
            'Browse by time or album',
            'Timeline groups media by capture date, while Albums and Favorites provide quicker collections for repeat viewing.',
          ),
          ZenithSupportItem(
            'Open the info panel',
            'Use media information to inspect dimensions, file details, and EXIF data before deciding whether to edit or share.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use hidden items intentionally',
            'Hide media for a cleaner gallery view, but remember that hiding changes the app index, not the original file permissions or Android storage.',
          ),
          ZenithSupportItem(
            'Edit a copy when possible',
            'Review the save choice in the editor. A new output protects the original better than saving over it.',
          ),
          ZenithSupportItem(
            'Open GPS data in maps',
            'Tap the map action only when you want the selected coordinate handed to your chosen maps app.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'The library is empty',
            'Recheck selected-photo or media permission, then use Recheck permissions. Android may have granted only a subset of the library.',
          ),
          ZenithSupportItem(
            'A video will not play',
            'Confirm the original file is still available and that the device can decode its format. Try opening the file with another installed player.',
          ),
          ZenithSupportItem(
            'EXIF location is missing',
            'The file may not contain GPS metadata, or Android may withhold it until media-location access is granted.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Report a media issue safely',
            'Include Android version, access mode, media type, and the screen where it failed. A screenshot is safer than sending the original media or its GPS coordinates.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Gallery] Feedback',
        body: 'Gallery workflow feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Gallery] Media issue',
        body: 'Android version:\nMedia type:\nAccess mode:\nWhat happened:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Gallery] Feature request',
        body: 'Gallery or editing feature I would like:\n',
      ),
    ),
  );

  static const keyboard = ZenithSupportProfile(
    id: 'keyboard',
    displayName: 'Keyboard',
    theme: ZenithSupportTheme(
      name: 'Quiet Keys',
      accent: Color(0xFF7954E8),
      accentSecondary: Color(0xFF5DA9E9),
      background: Color(0xFF121126),
      surface: Color(0xFF252144),
    ),
    capabilities: <String>[
      'On-device word suggestions, corrections, and auto-capitalization',
      'Emoji picker, multiple keyboard themes, and control-center settings',
      'Opt-in clipboard history with pinning, favorites, and expiry',
    ],
    networkServices: <String>[
      'No network client or remote suggestion service is implemented.',
      'Suggestions are generated from bundled and locally learned words; clipboard history is stored in the local SQLite database when enabled.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'As an Android input method, Keyboard can receive text from the fields where you choose to use it. Its suggestion engine runs on-device.',
      localData: <String>[
        'Keyboard theme and typing preferences in local preferences',
        'Clipboard text, timestamps, pins, and favorites only when clipboard history is enabled; expired unpinned items are purged',
      ],
      permissions: <String>[
        'Android input-method access is required for Keyboard to type into the focused field; Android displays its system warning for keyboard apps.',
        'The app declares system-alert-window access for its keyboard service behavior. Password-field suggestions are suppressed by the app.',
      ],
      userChoices:
          'Choose another keyboard in Android settings, disable clipboard history and clear its history in Keyboard, or clear app data. Text entered through another keyboard is not processed by Keyboard.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Keyboard is an input method and clipboard utility. Choose it only when you are comfortable with Android routing focused-field text through the selected keyboard.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Input method behavior',
          'The app can insert and process text needed to show keys, corrections, and suggestions in the focused field. Android and the target app control which fields accept input.',
        ),
        ZenithLegalSection(
          'Clipboard choice',
          'Clipboard history is opt-in. Review its expiry setting before using it for sensitive text, and clear history after copying passwords, codes, or private messages.',
        ),
        ZenithLegalSection(
          'Availability',
          'Keyboard behavior depends on Android input-method settings, target-app field types, and manufacturer keyboard rules. It cannot silently replace another default keyboard.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Enable the keyboard',
            'Open the setup action, enable Keyboard in Android keyboard settings, then use the system picker to select it for a text field.',
          ),
          ZenithSupportItem(
            'Try a suggestion',
            'Type in a normal text field and tap a suggestion. Suggestions are hidden in password fields and are calculated on the device.',
          ),
          ZenithSupportItem(
            'Decide on clipboard history',
            'Open Settings > Clipboard and enable saving only if you want recent copied text available inside the keyboard.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Tune expiry',
            'Set clipboard expiry to a short window for everyday snippets, or turn it off only when the risk of retaining copied text is acceptable.',
          ),
          ZenithSupportItem(
            'Keep suggestions local',
            'Learned words and context stay in the local suggestion data. No remote model or suggestion request is used.',
          ),
          ZenithSupportItem(
            'Make the keyboard yours',
            'Choose a theme, adjust capitalization and correction behavior, and open the control center from the keyboard settings screen.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Keyboard is not in the keyboard list',
            'Open Android Settings > System > Keyboard and enable the Keyboard input method. Android may require a second confirmation before selection.',
          ),
          ZenithSupportItem(
            'Clipboard entries are missing',
            'Confirm saving is enabled, check the expiry value, and remember that unpinned entries are removed when they expire or when history is cleared.',
          ),
          ZenithSupportItem(
            'Suggestions look wrong',
            'Check that the field is not a password field, disable smart predictions to compare behavior, and clear local learned data if the app provides that action.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Never include typed secrets',
            'Tell us Android version, target app category, keyboard selection state, and the visible behavior. Do not paste passwords, messages, or clipboard contents into a report.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Keyboard] Feedback',
        body: 'Typing or keyboard setup feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Keyboard] Input or clipboard issue',
        body:
            'Android version:\nKeyboard enabled/selected:\nTarget field type:\nVisible issue:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Keyboard] Feature request',
        body: 'Keyboard feature I would like:\n',
      ),
    ),
  );

  static const notes = ZenithSupportProfile(
    id: 'notes',
    displayName: 'Notes',
    theme: ZenithSupportTheme(
      name: 'Ink Garden',
      accent: Color(0xFF00FF88),
      accentSecondary: Color(0xFF8A2BE2),
      background: Color(0xFF041812),
      surface: Color(0xFF08261E),
    ),
    capabilities: <String>[
      'Rich text, Markdown, code blocks, checklists, folders, labels, and search',
      'Ink drawing, word cloud views, reminders, and trash',
      'Export to text, PDF, HTML, CSV, or a user-selected destination',
    ],
    networkServices: <String>[
      'No notes sync or Colibry-hosted notes endpoint is implemented.',
      'Explicit exports or shares can hand note content to a destination you choose; the app does not send exports automatically.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Notes stores notes and organization data in the local SQLite database. There is no account or automatic cloud sync in the current build.',
      localData: <String>[
        'Note text, rich-text markup, folders, labels, checklists, trash state, and editor preferences',
        'Reminder choices, local search data, and export preferences',
      ],
      permissions: <String>[
        'Notification access is used for optional note reminders.',
        'Microphone and photo access are requested only when you use speech input or image insertion; file and share pickers handle explicit exports.',
      ],
      userChoices:
          'Delete notes from the app or trash, clear app data, revoke optional permissions in Android settings, and share or export only the notes you select.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Notes is a local writing and organization tool. Keep your own backup for notes that matter because local app data can be cleared or lost with the device.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Your writing',
          'You retain responsibility for the notes, images, code, and other material you enter or attach, including any rights needed to export or share it.',
        ),
        ZenithLegalSection(
          'Reminders and exports',
          'Reminder delivery depends on Android notifications. Export output depends on the selected format, destination, available storage, and the app that receives a shared file.',
        ),
        ZenithLegalSection(
          'Local data and backups',
          'The current build does not synchronize notes to a Colibry server. Use an export or another backup before clearing app data, deleting the trash, or changing devices.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Create a note',
            'Start from the home screen, add a title and body, then place the note in a folder or apply labels when you want it organized.',
          ),
          ZenithSupportItem(
            'Find it later',
            'Use Search for words in a note, Folders for structure, Labels for cross-cutting topics, and Trash for recently removed notes.',
          ),
          ZenithSupportItem(
            'Add optional input',
            'Use checklist blocks, code blocks, drawing, speech, or an image only when the editor feature suits the note.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use Markdown and code deliberately',
            'Markdown formatting and code blocks preserve different kinds of structure. Keep code in a code block when readability or export matters.',
          ),
          ZenithSupportItem(
            'Set a reminder on the note',
            'A reminder is tied to the local device. Allow notifications and keep the note in the app until the scheduled time.',
          ),
          ZenithSupportItem(
            'Export a copy before a big edit',
            'Choose the format and destination explicitly. Export is a copy operation unless you replace the original file yourself.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'A note is not in search',
            'Save the note, check the selected folder and labels, and search for a distinctive word rather than only the title.',
          ),
          ZenithSupportItem(
            'A reminder did not show',
            'Check notification permission, Android battery rules, the reminder time zone, and whether the note was deleted or moved to Trash.',
          ),
          ZenithSupportItem(
            'Speech or image input is unavailable',
            'Grant microphone or photo access only when prompted for that feature, then retry from the editor. The core text editor does not need either permission.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Report without exposing a note',
            'Include editor mode, export format, permission state, and steps to reproduce. Replace private text with placeholders before sending screenshots or examples.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Notes] Feedback',
        body: 'Writing or organization feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Notes] Note or export issue',
        body:
            'Editor feature:\nExport format (if any):\nPermission state:\nWhat happened:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Notes] Feature request',
        body: 'Notes feature I would like:\n',
      ),
    ),
  );

  static const player = ZenithSupportProfile(
    id: 'player',
    displayName: 'Player',
    theme: ZenithSupportTheme(
      name: 'Waveform Night',
      accent: Color(0xFF00FFE0),
      accentSecondary: Color(0xFFFF2E93),
      background: Color(0xFF07050E),
      surface: Color(0xFF100D1F),
    ),
    capabilities: <String>[
      'Local audio and video library with folders, artists, albums, tracks, and playlists',
      'Media-kit playback, queue controls, spectrum timeline, sleep timer, and foreground controls',
      'Optional lyrics lookup and user-provided network streams',
    ],
    networkServices: <String>[
      'Optional lyrics lookup sends the selected artist and title to api.lyrics.ovh.',
      'Remote playback can connect to a URL you enter, including HTTP, HTTPS, RTMP, RTMPS, RTSP, or UDP streams.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Player indexes media selected from local storage and keeps library, playlist, statistics, and settings data on the device.',
      localData: <String>[
        'Track paths and metadata, playlists, play statistics, cover-art cache, and player preferences',
        'Lyrics results cached for the current library session when lyrics lookup is enabled',
      ],
      permissions: <String>[
        'Audio and video access is used to discover and play local media.',
        'Wake-lock, foreground-service, and notification access support playback controls and the sleep timer.',
      ],
      userChoices:
          'Turn off lyrics, remove remote stream URLs, clear the library or app data, revoke media/notification access, or uninstall the app. Clearing the library does not delete the source media files.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Player is a media playback tool. Use media and streams you are authorized to access and keep independent copies of anything important.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Media and URLs',
          'You are responsible for the files and stream URLs you choose. A remote stream remains subject to the host, provider, carrier, and network terms that apply to it.',
        ),
        ZenithLegalSection(
          'Lyrics and metadata',
          'Lyrics lookup is optional and uses the external lyrics service when enabled. Results, availability, and rights are controlled by that service and the source content.',
        ),
        ZenithLegalSection(
          'Playback limits',
          'Foreground services, notifications, codecs, device storage, and operating-system rules can affect playback, background controls, and sleep-timer behavior.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Build the library',
            'Grant media access, open the folder picker, and select the folders that contain your audio or video files. Refresh metadata after adding files.',
          ),
          ZenithSupportItem(
            'Start playback',
            'Open Tracks, Albums, Artists, or Folders and tap a track. The mini-player keeps the current queue visible while you browse.',
          ),
          ZenithSupportItem(
            'Use optional lyrics',
            'Enable lyrics in Settings, choose a track with artist and title metadata, and request lyrics only when you want the external lookup.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Shape the queue',
            'Use playlists and the now-playing queue for deliberate listening. Refresh metadata when a file has changed outside the app.',
          ),
          ZenithSupportItem(
            'Use the sleep timer',
            'Choose a duration in Settings or the player controls. Playback pauses when the timer expires, provided the service is allowed to remain active.',
          ),
          ZenithSupportItem(
            'Protect private metadata',
            'Turn off notification metadata if track titles should not appear in playback notifications or the lock screen.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Tracks are not listed',
            'Recheck media permission, confirm the selected folder, and run Refresh metadata. Unsupported or unreadable files may be skipped.',
          ),
          ZenithSupportItem(
            'Playback stops in the background',
            'Allow notifications and foreground-service behavior, check battery restrictions, and confirm another app is not taking audio focus.',
          ),
          ZenithSupportItem(
            'Lyrics are empty',
            'Check the artist and title tags, connectivity, and the optional lyrics setting. lyrics.ovh may not have a matching result.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Report playback without sharing media',
            'Include file type, local or remote source, permission state, device/OS, and the visible error. Do not attach copyrighted media or private stream URLs unless you choose to.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Player] Feedback',
        body: 'Playback or library feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Player] Playback issue',
        body:
            'Local or remote source:\nMedia type:\nMedia permission:\nVisible error:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Player] Feature request',
        body: 'Player feature I would like:\n',
      ),
    ),
  );

  static const pdf = ZenithSupportProfile(
    id: 'pdf',
    displayName: 'PDF',
    theme: ZenithSupportTheme(
      name: 'Document Violet',
      accent: Color(0xFF8A2BE2),
      accentSecondary: Color(0xFF00E5FF),
      background: Color(0xFF0F071D),
      surface: Color(0xFF160D25),
    ),
    capabilities: <String>[
      'Open PDF files through Android documents and shared-file intents',
      'Page navigation, zoom, text selection, search, bookmarks, and preview layouts',
      'Edit supported document content, save a copy, and share the selected PDF',
    ],
    networkServices: <String>[
      'No PDF upload, sync, or Colibry-hosted document endpoint is implemented.',
      'Android document picker and the system share sheet can hand a selected URI or saved copy to another app you choose.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'PDF reads documents selected through Android and keeps reader state in local preferences. It does not send document contents to a Colibry server.',
      localData: <String>[
        'Recent document URIs, page bookmarks, zoom/DPI defaults, preview layout, theme, and onboarding state',
        'Temporary reader or edited-copy files while a PDF operation is in progress',
      ],
      permissions: <String>[
        'The Android document picker grants access to the PDF the user selects; broad storage permission is not required by the current main manifest.',
        'Sharing or opening a saved copy gives the chosen system app access to that copy.',
      ],
      userChoices:
          'Clear recent documents and bookmarks in the app where available, remove temporary files, clear app data, or revoke access from Android document settings. The original PDF remains under your control.',
    ),
    terms: ZenithTermsContent(
      overview:
          'PDF is a reader and editor for documents you are authorized to open. Keep an independent copy before editing or deleting a document.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Documents and rights',
          'You are responsible for the PDFs you open, edit, save, and share, including any copyright, access, or confidentiality obligations attached to them.',
        ),
        ZenithLegalSection(
          'Editing and copies',
          'Review the output path and save-copy choice before replacing a document. File handlers, storage space, and PDF features can vary by device and document.',
        ),
        ZenithLegalSection(
          'External handlers',
          'The document picker, open-with action, and share sheet are Android capabilities. A receiving app can copy, transmit, or otherwise process the file under its own terms.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Open a document',
            'Tap Open and choose a PDF from the Android document picker, or open a PDF from another app with PDF.',
          ),
          ZenithSupportItem(
            'Read and navigate',
            'Swipe pages, use the page controls, pinch to zoom, and open preview layout when you want a faster page overview.',
          ),
          ZenithSupportItem(
            'Search or bookmark',
            'Use Find in document for text and the bookmark action to return to important pages later.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Choose a reader layout',
            'Page preview can be hidden, shown as a row, or shown as a column. Pick the layout that fits a short scan or long reading session.',
          ),
          ZenithSupportItem(
            'Save an edited copy',
            'Use Save edited copy when you want to preserve the source. Confirm the destination before sharing the result.',
          ),
          ZenithSupportItem(
            'Select text carefully',
            'Text selection depends on the PDF structure. Scanned pages may not contain selectable text even when they look readable.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'A PDF will not open',
            'Try selecting it again through Open, confirm the URI still points to the file, and check whether another reader can open the document.',
          ),
          ZenithSupportItem(
            'Search finds nothing',
            'The document may be image-only or use a text encoding the reader cannot extract. Try a selectable-text PDF or use its original source.',
          ),
          ZenithSupportItem(
            'An edit was not saved',
            'Check the destination and available storage, then use Save edited copy again. Do not assume a failed save changed the original.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Report the document behavior, not the document',
            'Include Android version, PDF size/page count, operation, and error text. Do not attach a confidential PDF unless you have permission and choose to.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[PDF] Feedback',
        body: 'Reader or document workflow feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[PDF] Document issue',
        body:
            'Android version:\nPDF operation:\nApproximate page count/size:\nError:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[PDF] Feature request',
        body: 'PDF reader feature I would like:\n',
      ),
    ),
  );

  static const weather = ZenithSupportProfile(
    id: 'weather',
    displayName: 'Weather',
    theme: ZenithSupportTheme(
      name: 'Forecast Sky',
      accent: Color(0xFF00E5FF),
      accentSecondary: Color(0xFFFFA500),
      background: Color(0xFF07050E),
      surface: Color(0xFF100D1F),
    ),
    capabilities: <String>[
      'Current conditions plus hourly and seven-day forecasts',
      'Air quality, warnings, precipitation, wind, sun, moon, and weather maps',
      'Saved locations, current-location lookup, widgets, units, and animated sky views',
    ],
    networkServices: <String>[
      'Forecast, air-quality, warnings, and geocoding requests use Open-Meteo endpoints.',
      'The weather map loads tiles from tile.openstreetmap.org; planet information can open Wikipedia links; the selected provider receives the requested location or search text.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Weather stores saved locations and cached forecasts locally. A location is sent to the selected weather/geocoding service only when the related data is requested.',
      localData: <String>[
        'Saved location names and coordinates, cached forecast/air-quality/warning data, units, and display preferences',
        'Widget configuration and the last selected forecast location',
      ],
      permissions: <String>[
        'Fine or coarse location is optional and is used to find the current forecast when you choose current location.',
        'The app does not need contacts, media, microphone, or camera access for weather features.',
      ],
      userChoices:
          'Use a manually searched location instead of current location, remove saved places, clear weather cache/app data, revoke location access, or avoid opening the map and external information links.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Weather presents provider data and visualizations for planning. It is not a substitute for official emergency, aviation, medical, or local authority guidance.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Forecast data',
          'Weather, air-quality, and warning information can be delayed, incomplete, unavailable, or inaccurate for a specific place. Check official local sources for safety decisions.',
        ),
        ZenithLegalSection(
          'Locations and maps',
          'You choose whether to use current location, search for a city, or open a map. Open-Meteo, OpenStreetMap, Wikipedia, and any maps app you select have their own terms and availability.',
        ),
        ZenithLegalSection(
          'Alerts and widgets',
          'Warnings, widgets, notifications, and background refresh depend on network access, provider responses, Android battery rules, and launcher behavior.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Choose a place',
            'Search for a city or use current location. Grant location access only if you want the app to determine the place for you.',
          ),
          ZenithSupportItem(
            'Read the forecast',
            'The home view combines current conditions, hourly details, a seven-day outlook, and supporting metrics such as wind and UV.',
          ),
          ZenithSupportItem(
            'Add a widget',
            'Choose a weather widget style from Android and configure its saved location. Open the app when you want to refresh local cache data.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Compare hourly conditions',
            'Use the hourly detail view for precipitation probability, apparent temperature, visibility, wind direction, and pressure rather than only the headline temperature.',
          ),
          ZenithSupportItem(
            'Use warnings as a prompt',
            'Open the warning detail and compare it with official local guidance before changing travel or safety plans.',
          ),
          ZenithSupportItem(
            'Keep maps optional',
            'Weather data works without opening the map. Map tiles and external planet information are separate links with separate providers.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Forecast is stale',
            'Pull to refresh or retry with connectivity. Open-Meteo responses are cached to avoid repeating the same request, so a cached result can remain visible.',
          ),
          ZenithSupportItem(
            'Current location is wrong',
            'Check Android location permission, device location services, and the selected place. Use manual search when you do not want to share device coordinates.',
          ),
          ZenithSupportItem(
            'Map tiles are blank',
            'Check connectivity and try again. The map depends on OpenStreetMap tile availability and does not control the provider response.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Report a forecast mismatch carefully',
            'Include the selected place, forecast section, request time, and provider error. Do not include exact coordinates unless they are needed to reproduce the issue.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Weather] Feedback',
        body: 'Forecast or weather-view feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Weather] Forecast issue',
        body:
            'Selected place (city only if possible):\nForecast section:\nRequest time:\nVisible error or mismatch:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Weather] Feature request',
        body: 'Weather feature I would like:\n',
      ),
    ),
  );

  static const phone = ZenithSupportProfile(
    id: 'phone',
    displayName: 'Phone',
    theme: ZenithSupportTheme(
      name: 'Call Glass',
      accent: Color(0xFF0A84FF),
      accentSecondary: Color(0xFF30D158),
      background: Color(0xFF05080C),
      surface: Color(0xFF1C1C1E),
    ),
    capabilities: <String>[
      'Keypad, contacts, favorites, recents, speed dial, and call overlays',
      'Native calling, call screening, blocked numbers, ringtone choices, and DND exceptions',
      'Optional games, custom appearance, pocket mode, flip-for-speaker, and SMS hand-off',
    ],
    networkServices: <String>[
      'Calls and SMS are handled by Android, Telecom, the default SMS app, and your carrier; Phone has no call or message server endpoint.',
      'WhatsApp actions open whatsapp:// or https://wa.me links only when you choose a WhatsApp action.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Phone reads device contacts and call-log data for phone features when you grant Android access. Settings and speed-dial choices are stored locally.',
      localData: <String>[
        'Appearance, ringtone, notification, DND, motion, speed-dial, and call-behavior preferences',
        'In-memory contact and call-log caches used to render Contacts and Recents; calls and SMS remain governed by Android and the carrier',
      ],
      permissions: <String>[
        'Phone, contacts, call-log, notification, microphone/audio, camera/image, overlay, modify-settings, DND, battery, and related permissions are requested only by the features that use them.',
        'The app can register Android call services and is intended to operate as a phone/dialer app on supported devices.',
      ],
      userChoices:
          'Revoke individual permissions, clear blocked numbers/speed dials and app settings, choose another default phone app, or uninstall. Do not revoke call access during an active call.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Phone is a calling and contact interface. It depends on Android Telecom, the device, the carrier, and optional third-party communication apps.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Calls and messages',
          'You are responsible for the numbers you call, messages you initiate through the default SMS app, and any carrier charges or recording obligations that apply to your use.',
        ),
        ZenithLegalSection(
          'Permissions and defaults',
          'Incoming-call overlays, call screening, contacts, recents, notifications, and system ringtone controls require the related Android permissions and may require Phone to be selected as a supported default or service.',
        ),
        ZenithLegalSection(
          'Safety and availability',
          'Do not rely on the app as the only emergency communication path. Device, carrier, Telecom, permission, battery, and third-party app behavior can interrupt calling features.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Make a call',
            'Open Keypad, enter a number, and tap the green call button. You can also call from Contacts, Favorites, or Recents after granting the related access.',
          ),
          ZenithSupportItem(
            'Send a text',
            'Tap the message action beside a number to open the default SMS app with the recipient prepared. Phone does not deliver SMS itself.',
          ),
          ZenithSupportItem(
            'Add a contact',
            'Open Contacts, tap the add action, enter the name and number, and save through the Android contacts provider.',
          ),
          ZenithSupportItem(
            'View call history',
            'Recents shows incoming, outgoing, and missed calls read from the Android call log when permission is granted.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use speed dial',
            'Settings > Manage speed dial assigns contacts to keypad numbers 2-9. Long-press an assigned number to call quickly.',
          ),
          ZenithSupportItem(
            'Control unwanted calls',
            'Favorites, Blocked Numbers, call screening, and DND exception settings each affect a different part of incoming-call behavior.',
          ),
          ZenithSupportItem(
            'Open Favorites quickly',
            'Tap the star beside a contact to keep that person available from the Favorites view and eligible for the related DND preference.',
          ),
          ZenithSupportItem(
            'Block a number',
            'Open Settings > Blocked Numbers to add a number that should be rejected by the phone service when supported by Android.',
          ),
          ZenithSupportItem(
            'Choose a ringtone',
            'Settings > Phone Ringtone lets you choose a custom tone and, where supported, assign tones for specific contacts.',
          ),
          ZenithSupportItem(
            'Allow important calls through DND',
            'Use the DND exception setting for favorites or repeated callers only when you want Android to allow those interruptions.',
          ),
          ZenithSupportItem(
            'Shape the call screen',
            'Appearance includes the glass/material style, accent, animation speed, and optional custom call background.',
          ),
          ZenithSupportItem(
            'Use motion features',
            'Pocket mode changes ringtone behavior in a pocket or bag, and Flip for Speaker can switch an active call when the device is turned over.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Contacts are missing',
            'Grant Contacts permission, reopen the Contacts tab, and retry. Phone only displays contacts Android makes available to it.',
          ),
          ZenithSupportItem(
            'Call notifications are missing',
            'Open Settings > App Notifications and enable call alerts. Also check the DND exception and battery settings for Phone.',
          ),
          ZenithSupportItem(
            'The incoming call screen is absent',
            'Check Display over other apps, notifications, battery restrictions, and whether the Android call service is enabled for Phone.',
          ),
          ZenithSupportItem(
            'A call does not connect',
            'Confirm the device has carrier service, the number is valid, Phone permission is granted, and another dialer has not become the active default.',
          ),
          ZenithSupportItem(
            'WhatsApp action does nothing',
            'Install or enable WhatsApp, then retry. The action falls back to a web link only when Android can open it.',
          ),
          ZenithSupportItem(
            'The app closes on launch',
            'Try clearing the app cache from Android Settings > Apps > Phone > Storage, then reopen it. Keep app data intact while troubleshooting so local settings are not removed.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Keep call details private',
            'Include the feature, Android version, permission state, and a redacted number or screenshot. Never send full contact books, call logs, or message contents unless necessary and authorized.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Phone] Feedback',
        body: 'Phone feature feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Phone] Calling issue',
        body:
            'Feature (keypad/contacts/recents/call screen):\nAndroid version:\nPermission state:\nWhat happened:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Phone] Feature request',
        body: 'Phone feature I would like:\n',
      ),
    ),
  );

  static const gameCenter = ZenithSupportProfile(
    id: 'game-center',
    displayName: 'Game Center',
    theme: ZenithSupportTheme(
      name: 'Arcade Pulse',
      accent: Color(0xFFFFA500),
      accentSecondary: Color(0xFFFF2E93),
      background: Color(0xFF1B0700),
      surface: Color(0xFF260D04),
    ),
    capabilities: <String>[
      'Offline arcade hub with a curated set of playable games',
      'Per-game best scores and play counts',
      'Theme selection and reduced-motion accessibility setting',
    ],
    networkServices: <String>[
      'Games and score tracking work offline; no account, game server, or leaderboard endpoint is implemented.',
      'The app does not request Internet access. Device vibration is used when supported by a game.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Game Center is an offline arcade app. Scores, play counts, theme, and reduced-motion preference are stored locally.',
      localData: <String>[
        'Best scores and play counts keyed by the local game IDs',
        'Selected theme and reduced-motion preference',
      ],
      permissions: <String>[
        'Vibration is declared for game feedback.',
        'The app does not request contacts, location, media, microphone, camera, or network access.',
      ],
      userChoices:
          'Scores can be reset by clearing app data; reduce motion can be changed in Settings; uninstalling removes the app-local records.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Game Center provides offline games for entertainment. Scores are local records, not an online ranking or achievement service.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Play and scores',
          'Use the games for entertainment and understand that score handling, timing, and input behavior can vary by device. Local scores are not guaranteed to survive app-data removal.',
        ),
        ZenithLegalSection(
          'Accessibility choices',
          'Reduced motion changes visual movement in supported screens. It may not change every animation or game effect.',
        ),
        ZenithLegalSection(
          'Device behavior',
          'Vibration and performance depend on the device. Do not play while driving or in situations where game attention could create a risk.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Pick a game',
            'Open Game Center, select a game card, and use its on-screen controls. The game starts locally without an account.',
          ),
          ZenithSupportItem(
            'Read the score panel',
            'Best score and play count are tracked separately for each game on this device.',
          ),
          ZenithSupportItem(
            'Set the pace',
            'Open the theme and accessibility controls to choose a visual theme or reduce motion before playing.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Play offline',
            'No connection is needed for the game catalog or score recording, so the arcade remains usable in airplane mode.',
          ),
          ZenithSupportItem(
            'Protect a run',
            'Use the pause or end control supplied by the game before leaving it. Android may stop a game if the process is removed.',
          ),
          ZenithSupportItem(
            'Reduce visual motion',
            'Enable Reduce motion from Settings for still backgrounds and calmer suite transitions where supported.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'A score did not save',
            'Finish the game normally and wait for the result screen. A forced process stop or cleared app data can interrupt local persistence.',
          ),
          ZenithSupportItem(
            'Controls feel delayed',
            'Close other heavy apps, check device performance, and try a supported game again. The arcade does not use a remote game server.',
          ),
          ZenithSupportItem(
            'Vibration is absent',
            'Check the device vibration setting and whether the current game uses haptic feedback. Vibration is optional feedback, not a game requirement.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Describe the run',
            'Include game name, device/Android version, control used, and whether the issue happened before or after the score screen. No account or score upload is needed.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Game Center] Feedback',
        body: 'Arcade or game selection feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Game Center] Game issue',
        body:
            'Game name:\nDevice/Android version:\nInput used:\nWhat happened:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Game Center] Feature request',
        body: 'Game or arcade feature I would like:\n',
      ),
    ),
  );

  static const vault = ZenithSupportProfile(
    id: 'vault',
    displayName: 'Password Manager',
    theme: ZenithSupportTheme(
      name: 'Vault Signal',
      accent: Color(0xFFFFCC00),
      accentSecondary: Color(0xFF8A2BE2),
      background: Color(0xFF0F071D),
      surface: Color(0xFF160D25),
    ),
    capabilities: <String>[
      'Encrypted local vault for logins, cards, identities, passkeys, and secure notes',
      'Master-password unlock, device verification preference, privacy masking, and auto-lock',
      'Encrypted backup envelope and staged import/recovery flows',
    ],
    networkServices: <String>[
      'Password Manager has no account, sync, telemetry, or cloud-vault endpoint in the current build.',
      'Website fields are stored as vault content; opening a website is a user action outside the vault renderer.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Password Manager encrypts vault items before storing them in Android secure storage. The master password and decrypted vault are kept in memory while unlocked.',
      localData: <String>[
        'Encrypted vault envelope, backup envelope, and temporary staged envelope in secure storage',
        'Auto-lock, biometric preference, privacy masking, theme, and other non-secret settings in local preferences',
      ],
      permissions: <String>[
        'Secure storage and cryptography libraries protect the local vault; the app does not request contacts, storage, network, camera, or microphone access.',
        'Clipboard use is user-initiated for copying a field and is cleared when the vault locks or is deleted where the platform allows.',
      ],
      userChoices:
          'Lock the vault, delete it from Settings, clear app data, or uninstall. Keep the master password and any encrypted backup separate; deleting the only vault copy cannot be undone.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Password Manager is a local encrypted vault. It is not a recovery service, identity provider, or guarantee that a forgotten master password can be recovered.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Your secrets and password',
          'You are responsible for the items entered into the vault, the strength and confidentiality of the master password, and the devices or backups where you store encrypted data.',
        ),
        ZenithLegalSection(
          'Backup and deletion',
          'An encrypted backup still requires the master password. Review an export before relying on it, and understand that deleting the local vault or losing both password and backup can make the data inaccessible.',
        ),
        ZenithLegalSection(
          'Security boundaries',
          'No app can protect secrets from an unlocked or compromised device, malicious accessibility or screen-capture tools, or a master password that has been disclosed.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Create the vault',
            'Choose a strong master password, confirm it, and decide whether to start with the sample items. The password is the vault key.',
          ),
          ZenithSupportItem(
            'Add an item',
            'Choose a login, card, identity, passkey, or secure note, fill only the fields you need, and save to encrypt the updated vault.',
          ),
          ZenithSupportItem(
            'Lock when finished',
            'Use Lock vault or let auto-lock protect the session. Privacy mode keeps passwords, codes, and notes masked until you reveal them.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use health checks as prompts',
            'Weak, old, or reused-password counts help prioritize changes; they do not send vault contents anywhere.',
          ),
          ZenithSupportItem(
            'Back up the envelope',
            'Export an encrypted copy before moving devices and store it separately from the master password. Test your recovery plan without exposing the plaintext.',
          ),
          ZenithSupportItem(
            'Keep clipboard exposure short',
            'Copy a password only when needed, clear it after use, and lock the vault so the app can clear its own clipboard state.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'The password is rejected',
            'Check capitalization and spelling. Password Manager cannot reset a master password without a valid recovery path and does not receive it.',
          ),
          ZenithSupportItem(
            'The vault locks unexpectedly',
            'Review auto-lock duration, app lifecycle behavior, and device security settings. Unlock again with the master password.',
          ),
          ZenithSupportItem(
            'A backup will not import',
            'Use a complete encrypted backup, verify the master password, and keep the original vault untouched until the imported items are reviewed.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Never send secrets',
            'Include app version, vault state, and the visible error only. Never include your master password, decrypted item values, recovery file, or screenshots of secrets.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Password Manager] Feedback',
        body: 'Vault workflow feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Password Manager] Vault issue',
        body:
            'Vault state (setup/locked/unlocked):\nFeature:\nDevice/OS:\nVisible error (no secrets):\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Password Manager] Feature request',
        body: 'Vault feature I would like:\n',
      ),
    ),
  );

  static const converter = ZenithSupportProfile(
    id: 'converter',
    displayName: 'Converter',
    theme: ZenithSupportTheme(
      name: 'Transcode Ember',
      accent: Color(0xFFFFA500),
      accentSecondary: Color(0xFF8A2BE2),
      background: Color(0xFF1B0700),
      surface: Color(0xFF260D04),
    ),
    capabilities: <String>[
      'Validate YouTube video and playlist links and show track metadata',
      'Queue downloads and convert supported audio output to AAC 256 kbps',
      'Progress, cancellation, completion notifications, local output, and sharing',
    ],
    networkServices: <String>[
      'The bundled yt-dlp channel contacts YouTube and its delivery services for a URL you submit; thumbnail downloads use the URL returned for that track.',
      'No Colibry account or conversion-upload endpoint is implemented; conversion and AAC encoding run on the device after download.',
    ],
    privacy: ZenithPrivacyData(
      overview:
          'Converter processes a user-submitted YouTube URL and downloaded media to create a local AAC file. URLs and media metadata leave the device only when a conversion needs the selected external services.',
      localData: <String>[
        'Conversion jobs, output paths, settings, notification IDs, and temporary thumbnails',
        'Downloaded and converted media saved to the local output location you choose',
      ],
      permissions: <String>[
        'Internet access is required for YouTube metadata/media and thumbnail requests.',
        'Storage/media access is used for output and sharing; notification access is optional for completion alerts.',
      ],
      userChoices:
          'Cancel or delete jobs and outputs from the app or file system, disable completion notifications, clear app data and temporary files, and submit only URLs/content you are authorized to use.',
    ),
    terms: ZenithTermsContent(
      overview:
          'Converter downloads and converts media from supported YouTube links for local use. You must have the right to access and convert the content you submit.',
      sections: <ZenithLegalSection>[
        ZenithLegalSection(
          'Content and platform rules',
          'You are responsible for copyright, permission, creator restrictions, and YouTube terms that apply to each URL. Converter does not grant permission to download or redistribute content.',
        ),
        ZenithLegalSection(
          'Output and limits',
          'The current build supports AAC 256 kbps output and applies download/output size limits. Keep the original URL and verify the generated file before deleting source material.',
        ),
        ZenithLegalSection(
          'External services',
          'YouTube, its delivery services, yt-dlp, Android storage, notification, and share components can change or become unavailable independently of Converter.',
        ),
      ],
    ),
    legalRevision: _revision,
    sections: <ZenithSupportSection>[
      ZenithSupportSection(
        title: 'Getting Started',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Submit a supported link',
            'Paste a YouTube video or playlist link into the home screen. The app validates the host before requesting metadata.',
          ),
          ZenithSupportItem(
            'Choose the output',
            'Review the track list, select AAC 256 kbps when available, choose an output folder, and start the conversion queue.',
          ),
          ZenithSupportItem(
            'Find the result',
            'Follow the progress card, open the completed file, or use Share to hand the local AAC output to another app.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Features & Tips',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Use playlist selection carefully',
            'Review the tracks before starting a playlist conversion so the queue contains only content you intend to process.',
          ),
          ZenithSupportItem(
            'Expect one encoder at a time',
            'Downloads may progress independently, but device AAC encoding is serialized to avoid native encoder pressure.',
          ),
          ZenithSupportItem(
            'Keep output organized',
            'Choose a stable output folder and review filenames and metadata before sharing or moving completed files.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Troubleshooting',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'The link is rejected',
            'Use a full YouTube watch, short, embed, live, or playlist URL. Other hosts are intentionally not accepted by the validator.',
          ),
          ZenithSupportItem(
            'Metadata or download fails',
            'Check connectivity, retry after a provider response changes, and confirm yt-dlp is ready. The service can reject unavailable or restricted content.',
          ),
          ZenithSupportItem(
            'The AAC file is missing',
            'Check output storage and permissions, wait for the conversion card to finish, and inspect failed-job details before restarting the same item.',
          ),
        ],
      ),
      ZenithSupportSection(
        title: 'Contact Us',
        items: <ZenithSupportItem>[
          ZenithSupportItem(
            'Report the job without sharing the media',
            'Include link host (not the full private URL), job stage, output format, Android version, and error text. Do not attach downloaded content unless you have the right to share it.',
          ),
        ],
      ),
    ],
    mail: ZenithMailContent(
      feedback: ZenithMailTemplate(
        subject: '[Converter] Feedback',
        body: 'Conversion workflow feedback:\n',
      ),
      bug: ZenithMailTemplate(
        subject: '[Converter] Conversion issue',
        body:
            'Job stage (validate/metadata/download/encode/save):\nOutput format:\nAndroid version:\nError:\n',
      ),
      feature: ZenithMailTemplate(
        subject: '[Converter] Feature request',
        body: 'Conversion feature I would like:\n',
      ),
    ),
  );

  static const List<ZenithSupportProfile> all = <ZenithSupportProfile>[
    calendar,
    calculator,
    clock,
    files,
    gallery,
    keyboard,
    notes,
    player,
    pdf,
    weather,
    phone,
    gameCenter,
    vault,
    converter,
  ];

  static const passwordManager = vault;

  static const Map<String, ZenithSupportProfile> byId =
      <String, ZenithSupportProfile>{
        'calendar': calendar,
        'calculator': calculator,
        'clock': clock,
        'files': files,
        'gallery': gallery,
        'keyboard': keyboard,
        'notes': notes,
        'player': player,
        'pdf': pdf,
        'weather': weather,
        'phone': phone,
        'game-center': gameCenter,
        'vault': vault,
        'password-manager': vault,
        'converter': converter,
      };

  static ZenithSupportProfile? forId(String id) => byId[id];
}
