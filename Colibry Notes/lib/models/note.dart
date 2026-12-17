import 'dart:convert';

import 'package:uuid/uuid.dart';

class NoteStrokePoint {
  final double x;
  final double y;

  const NoteStrokePoint({required this.x, required this.y});

  Map<String, dynamic> toMap() => {'x': x, 'y': y};

  factory NoteStrokePoint.fromMap(Map<String, dynamic> map) {
    return NoteStrokePoint(
      x: (map['x'] as num?)?.toDouble() ?? 0,
      y: (map['y'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// A lightweight, resolution-independent ink stroke. Strokes are stored as
/// points instead of an image so notes stay editable and remain small on disk.
class NoteStroke {
  final String id;
  final List<NoteStrokePoint> points;
  final int colorValue;
  final double width;
  final double opacity;
  final bool isHighlighter;

  NoteStroke({
    String? id,
    required List<NoteStrokePoint> points,
    required this.colorValue,
    required this.width,
    this.opacity = 1,
    this.isHighlighter = false,
  }) : id = id ?? const Uuid().v4(),
       points = List.unmodifiable(points);

  Map<String, dynamic> toMap() => {
    'id': id,
    'points': points.map((point) => point.toMap()).toList(),
    'colorValue': colorValue,
    'width': width,
    'opacity': opacity,
    'isHighlighter': isHighlighter,
  };

  factory NoteStroke.fromMap(Map<String, dynamic> map) {
    final rawPoints = map['points'] as List<dynamic>? ?? const [];
    return NoteStroke(
      id: map['id'] as String?,
      points: rawPoints
          .whereType<Map>()
          .map(
            (point) =>
                NoteStrokePoint.fromMap(Map<String, dynamic>.from(point)),
          )
          .toList(),
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFF00E5FF,
      width: (map['width'] as num?)?.toDouble() ?? 3,
      opacity: (map['opacity'] as num?)?.toDouble() ?? 1,
      isHighlighter: map['isHighlighter'] as bool? ?? false,
    );
  }
}

class ChecklistItem {
  final String id;
  String text;
  bool isDone;

  ChecklistItem({String? id, required this.text, this.isDone = false})
    : id = id ?? const Uuid().v4();

  Map<String, dynamic> toMap() => {'id': id, 'text': text, 'isDone': isDone};

  factory ChecklistItem.fromMap(Map<String, dynamic> map) => ChecklistItem(
    id: map['id'] as String?,
    text: map['text'] as String,
    isDone: map['isDone'] as bool? ?? false,
  );
}

class NoteAttachment {
  final String id;
  final String name;
  final String mimeType;
  final String dataBase64;
  final DateTime addedAt;

  NoteAttachment({
    String? id,
    required this.name,
    required this.mimeType,
    required this.dataBase64,
    DateTime? addedAt,
  }) : id = id ?? const Uuid().v4(),
       addedAt = addedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'mimeType': mimeType,
    'dataBase64': dataBase64,
    'addedAt': addedAt.toIso8601String(),
  };

  factory NoteAttachment.fromMap(Map<String, dynamic> map) => NoteAttachment(
    id: map['id'] as String?,
    name: map['name'] as String? ?? 'attachment',
    mimeType: map['mimeType'] as String? ?? 'application/octet-stream',
    dataBase64: map['dataBase64'] as String? ?? '',
    addedAt:
        DateTime.tryParse(map['addedAt'] as String? ?? '') ?? DateTime.now(),
  );
}

class NoteStorageLimits {
  const NoteStorageLimits._();

  static const int maxAttachmentsPerNote = 20;
  static const int maxAttachmentBytes = 8 * 1024 * 1024;
  static const int maxAttachmentBase64Length = 12 * 1024 * 1024;
  static const int maxAttachmentBase64Total = 32 * 1024 * 1024;
}

enum RecurringInterval { none, daily, weekly, monthly, yearly }

extension RecurringIntervalX on RecurringInterval {
  String get label {
    switch (this) {
      case RecurringInterval.none:
        return 'None';
      case RecurringInterval.daily:
        return 'Daily';
      case RecurringInterval.weekly:
        return 'Weekly';
      case RecurringInterval.monthly:
        return 'Monthly';
      case RecurringInterval.yearly:
        return 'Yearly';
    }
  }
}

class Note {
  final String id;
  String title;
  String content;
  String folderId;
  bool isPinned;
  bool isArchived;
  bool isTrashed;
  bool isChecklist;
  List<ChecklistItem> checklistItems;
  String color;
  List<String> labels;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;

  List<NoteAttachment> attachments;
  DateTime? reminderAt;
  bool reminderFired;
  RecurringInterval recurring;
  int? wordGoal;
  int? lastWordCount;
  String template;
  List<NoteStroke> inkStrokes;
  String pageStyle;
  String inkColor;
  double inkWidth;
  String textColor;

  Note({
    String? id,
    this.title = '',
    this.content = '',
    this.folderId = '',
    this.isPinned = false,
    this.isArchived = false,
    this.isTrashed = false,
    this.isChecklist = false,
    List<ChecklistItem>? checklistItems,
    this.color = '',
    List<String>? labels,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.deletedAt,
    List<NoteAttachment>? attachments,
    this.reminderAt,
    this.reminderFired = false,
    this.recurring = RecurringInterval.none,
    this.wordGoal,
    this.lastWordCount,
    this.template = '',
    List<NoteStroke>? inkStrokes,
    this.pageStyle = 'plain',
    this.inkColor = 'cyan',
    this.inkWidth = 3,
    this.textColor = '',
  }) : id = id ?? const Uuid().v4(),
       checklistItems = checklistItems ?? [],
       labels = labels ?? [],
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now(),
       attachments = attachments ?? [],
       inkStrokes = inkStrokes ?? [];

  int get wordCount {
    if (content.trim().isEmpty) return 0;
    return content.trim().split(RegExp(r'\s+')).length;
  }

  int get charCount => content.length;

  int get checklistDoneCount => checklistItems.where((i) => i.isDone).length;
  int get checklistTotalCount => checklistItems.length;
  double get checklistProgress =>
      checklistTotalCount == 0 ? 0.0 : checklistDoneCount / checklistTotalCount;

  double get wordGoalProgress {
    if (wordGoal == null || wordGoal! <= 0) return 0.0;
    return (wordCount / wordGoal!).clamp(0.0, 1.0);
  }

  String get preview {
    if (isChecklist && checklistItems.isNotEmpty) {
      final done = checklistDoneCount;
      final total = checklistTotalCount;
      return '$done/$total completed';
    }
    if (content.trim().isEmpty && inkStrokes.isNotEmpty) {
      return '${inkStrokes.length} ink stroke${inkStrokes.length == 1 ? '' : 's'}';
    }
    if (content.trim().isEmpty) return 'No content';
    final lines = content.trim().split('\n');
    final joined = lines.take(3).join(' ');
    return joined.length > 120 ? '${joined.substring(0, 120)}...' : joined;
  }

  /// A new independent note: do not reuse the source's database identity or lists.
  Note duplicate() {
    final now = DateTime.now();
    final data = toMap()
      ..['id'] = const Uuid().v4()
      ..['title'] = '$title (copy)'
      ..['createdAt'] = now.toIso8601String()
      ..['updatedAt'] = now.toIso8601String()
      ..['isPinned'] = false
      ..['reminderAt'] = null
      ..['reminderFired'] = false
      ..['recurring'] = RecurringInterval.none.name;
    return Note.fromMap(data);
  }

  Note copyWith({
    String? title,
    String? content,
    String? folderId,
    bool? isPinned,
    bool? isArchived,
    bool? isTrashed,
    bool? isChecklist,
    List<ChecklistItem>? checklistItems,
    String? color,
    List<String>? labels,
    DateTime? updatedAt,
    DateTime? deletedAt,
    List<NoteAttachment>? attachments,
    DateTime? reminderAt,
    bool? reminderFired,
    RecurringInterval? recurring,
    int? wordGoal,
    int? lastWordCount,
    String? template,
    List<NoteStroke>? inkStrokes,
    String? pageStyle,
    String? inkColor,
    double? inkWidth,
    String? textColor,
    bool clearReminder = false,
    bool clearWordGoal = false,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      folderId: folderId ?? this.folderId,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      isTrashed: isTrashed ?? this.isTrashed,
      isChecklist: isChecklist ?? this.isChecklist,
      checklistItems: checklistItems ?? this.checklistItems,
      color: color ?? this.color,
      labels: labels ?? this.labels,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      deletedAt: deletedAt ?? this.deletedAt,
      attachments: attachments ?? this.attachments,
      reminderAt: clearReminder ? null : (reminderAt ?? this.reminderAt),
      reminderFired: reminderFired ?? this.reminderFired,
      recurring: recurring ?? this.recurring,
      wordGoal: clearWordGoal ? null : (wordGoal ?? this.wordGoal),
      lastWordCount: lastWordCount ?? this.lastWordCount,
      template: template ?? this.template,
      inkStrokes: inkStrokes ?? this.inkStrokes,
      pageStyle: pageStyle ?? this.pageStyle,
      inkColor: inkColor ?? this.inkColor,
      inkWidth: inkWidth ?? this.inkWidth,
      textColor: textColor ?? this.textColor,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'content': content,
    'folderId': folderId,
    'isPinned': isPinned,
    'isArchived': isArchived,
    'isTrashed': isTrashed,
    'isChecklist': isChecklist,
    'checklistItems': checklistItems.map((i) => i.toMap()).toList(),
    'color': color,
    'labels': labels,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'deletedAt': deletedAt?.toIso8601String(),
    'attachments': attachments.map((a) => a.toMap()).toList(),
    'reminderAt': reminderAt?.toIso8601String(),
    'reminderFired': reminderFired,
    'recurring': recurring.name,
    'wordGoal': wordGoal,
    'lastWordCount': lastWordCount,
    'template': template,
    'inkStrokes': inkStrokes.map((stroke) => stroke.toMap()).toList(),
    'pageStyle': pageStyle,
    'inkColor': inkColor,
    'inkWidth': inkWidth,
    'textColor': textColor,
  };

  factory Note.fromMap(Map<String, dynamic> map) {
    DateTime? parseDate(String? value) {
      if (value == null) return null;
      return DateTime.tryParse(value);
    }

    return Note(
      id: map['id'] as String? ?? const Uuid().v4(),
      title: map['title'] as String? ?? '',
      content: map['content'] as String? ?? '',
      folderId: map['folderId'] as String? ?? '',
      isPinned: map['isPinned'] as bool? ?? false,
      isArchived: map['isArchived'] as bool? ?? false,
      isTrashed: map['isTrashed'] as bool? ?? false,
      isChecklist: map['isChecklist'] as bool? ?? false,
      checklistItems:
          (map['checklistItems'] as List<dynamic>?)
              ?.map((i) => ChecklistItem.fromMap(i as Map<String, dynamic>))
              .toList() ??
          [],
      color: map['color'] as String? ?? '',
      labels:
          (map['labels'] as List<dynamic>?)?.map((l) => l as String).toList() ??
          [],
      createdAt: parseDate(map['createdAt'] as String?) ?? DateTime.now(),
      updatedAt: parseDate(map['updatedAt'] as String?) ?? DateTime.now(),
      deletedAt: map['deletedAt'] != null
          ? DateTime.tryParse(map['deletedAt'] as String)
          : null,
      attachments:
          (map['attachments'] as List<dynamic>?)
              ?.map((a) => NoteAttachment.fromMap(a as Map<String, dynamic>))
              .toList() ??
          [],
      reminderAt: parseDate(map['reminderAt'] as String?),
      reminderFired: map['reminderFired'] as bool? ?? false,
      recurring: RecurringInterval.values.firstWhere(
        (e) => e.name == map['recurring'] as String?,
        orElse: () => RecurringInterval.none,
      ),
      wordGoal: map['wordGoal'] as int?,
      lastWordCount: map['lastWordCount'] as int?,
      template: map['template'] as String? ?? '',
      inkStrokes:
          (map['inkStrokes'] as List<dynamic>?)
              ?.whereType<Map>()
              .map(
                (stroke) =>
                    NoteStroke.fromMap(Map<String, dynamic>.from(stroke)),
              )
              .toList() ??
          [],
      pageStyle: map['pageStyle'] as String? ?? 'plain',
      inkColor: map['inkColor'] as String? ?? 'cyan',
      inkWidth: (map['inkWidth'] as num?)?.toDouble() ?? 3,
      textColor: map['textColor'] as String? ?? '',
    );
  }
}

bool noteAttachmentsFitStorage(Note note) {
  if (note.attachments.length > NoteStorageLimits.maxAttachmentsPerNote) {
    return false;
  }
  var totalEncodedBytes = 0;
  for (final attachment in note.attachments) {
    if (attachment.name.length > 256 ||
        attachment.mimeType.length > 128 ||
        attachment.dataBase64.isEmpty ||
        attachment.dataBase64.length >
            NoteStorageLimits.maxAttachmentBase64Length) {
      return false;
    }
    totalEncodedBytes += attachment.dataBase64.length;
    if (totalEncodedBytes > NoteStorageLimits.maxAttachmentBase64Total) {
      return false;
    }
    try {
      if (base64Decode(attachment.dataBase64).length >
          NoteStorageLimits.maxAttachmentBytes) {
        return false;
      }
    } catch (_) {
      return false;
    }
  }
  return true;
}

class NoteTemplate {
  final String name;
  final String description;
  final IconResolver iconResolver;
  final String Function() build;

  const NoteTemplate({
    required this.name,
    required this.description,
    required this.iconResolver,
    required this.build,
  });
}

typedef IconResolver = String Function();

class NoteTemplates {
  static final List<NoteTemplate> all = [
    NoteTemplate(
      name: 'Blank',
      description: 'Start with an empty note',
      iconResolver: () => 'file',
      build: () => '',
    ),
    NoteTemplate(
      name: 'Meeting Notes',
      description: 'Attendees, agenda, action items',
      iconResolver: () => 'users',
      build: () =>
          '''# Meeting Notes

**Date:** ${_today()}
**Attendees:** 

## Agenda
- 

## Discussion
- 

## Action Items
- [ ] 
- [ ] 

## Notes
''',
    ),
    NoteTemplate(
      name: 'Todo List',
      description: 'Simple task checklist',
      iconResolver: () => 'check-square',
      build: () => '''# Todo List

- [ ] First task
- [ ] Second task
- [ ] Third task
- [ ] 
- [ ] 
''',
    ),
    NoteTemplate(
      name: 'Journal',
      description: 'Daily journal entry',
      iconResolver: () => 'book-open',
      build: () => '''# Journal — ${_today()}

**Mood:** 

## What happened today
- 

## What I learned
- 

## What I\u0027m grateful for
- 

## Tomorrow
- 
''',
    ),
    NoteTemplate(
      name: 'Daily Standup',
      description: 'Quick standup update',
      iconResolver: () => 'zap',
      build: () => '''# Daily Standup — ${_today()}

**Yesterday:**
- 

**Today:**
- 

**Blockers:**
- 
''',
    ),
    NoteTemplate(
      name: 'Project Plan',
      description: 'Goals, milestones, tasks',
      iconResolver: () => 'target',
      build: () => '''# Project Plan

## Goal
- 

## Milestones
- [ ] 
- [ ] 
- [ ] 

## Tasks
- [ ] 
- [ ] 

## Resources
- 

## Risks
- 
''',
    ),
    NoteTemplate(
      name: 'Weekly Review',
      description: 'Reflect on the week',
      iconResolver: () => 'calendar',
      build: () => '''# Weekly Review — Week of ${_today()}

## Wins
- 

## Challenges
- 

## Lessons
- 

## Next Week\u0027s Focus
- [ ] 
- [ ] 
- [ ] 
''',
    ),
    NoteTemplate(
      name: 'Reading Notes',
      description: 'Book / article summary',
      iconResolver: () => 'book',
      build: () => '''# Reading Notes

**Title:** 
**Author:** 
**Source:** 

## Key Ideas
- 

## Quotes
> 

## My Take
- 

## Related
- 
''',
    ),
    NoteTemplate(
      name: 'Brainstorm',
      description: 'Capture all ideas',
      iconResolver: () => 'lightbulb',
      build: () => '''# Brainstorm

**Topic:** 

## Ideas
- 
- 
- 
- 

## Best Idea
- 

## Next Steps
- [ ] 
''',
    ),
  ];

  static String _today() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}
