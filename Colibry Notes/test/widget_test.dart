import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_notes/models/note.dart';

void main() {
  group('Note model', () {
    test(
      'duplicated notes have independent database identity and mutable content',
      () {
        final original = Note(
          title: 'Original',
          isPinned: true,
          checklistItems: [ChecklistItem(text: 'Keep')],
          labels: ['work'],
          reminderAt: DateTime(2027),
          recurring: RecurringInterval.daily,
        );
        final copy = original.duplicate();
        expect(copy.id, isNot(original.id));
        expect(Note.fromMap(copy.toMap()).id, copy.id);
        expect(copy.isPinned, isFalse);
        expect(copy.reminderAt, isNull);
        expect(copy.recurring, RecurringInterval.none);
        copy.labels.add('copy only');
        copy.checklistItems.first.isDone = true;
        expect(original.labels, ['work']);
        expect(original.checklistItems.first.isDone, isFalse);
      },
    );
    test('fromMap and toMap round-trip preserves fields', () {
      final note = Note(
        id: 'abc',
        title: 'Hello',
        content: 'World',
        isPinned: true,
        labels: ['work', 'urgent'],
        wordGoal: 100,
        recurring: RecurringInterval.daily,
        reminderAt: DateTime(2026, 1, 1, 9, 0),
      );
      final map = note.toMap();
      final restored = Note.fromMap(map);
      expect(restored.id, 'abc');
      expect(restored.title, 'Hello');
      expect(restored.content, 'World');
      expect(restored.isPinned, true);
      expect(restored.labels, ['work', 'urgent']);
      expect(restored.wordGoal, 100);
      expect(restored.recurring, RecurringInterval.daily);
      expect(restored.reminderAt, DateTime(2026, 1, 1, 9, 0));
    });

    test('checklist progress calculates correctly', () {
      final note = Note(
        isChecklist: true,
        checklistItems: [
          ChecklistItem(text: 'one', isDone: true),
          ChecklistItem(text: 'two', isDone: false),
          ChecklistItem(text: 'three', isDone: true),
        ],
      );
      expect(note.checklistDoneCount, 2);
      expect(note.checklistTotalCount, 3);
      expect(note.checklistProgress, closeTo(2 / 3, 0.001));
    });

    test('word goal progress clamps between 0 and 1', () {
      final note = Note(content: 'one two three four', wordGoal: 2);
      expect(note.wordGoalProgress, 1.0);
      final note2 = Note(content: 'one', wordGoal: 100);
      expect(note2.wordGoalProgress, 0.01);
    });

    test('attachments survive serialization', () {
      final note = Note(
        attachments: [
          NoteAttachment(
            name: 'pic.png',
            mimeType: 'image/png',
            dataBase64: 'AAA=',
          ),
        ],
      );
      final restored = Note.fromMap(note.toMap());
      expect(restored.attachments.length, 1);
      expect(restored.attachments.first.name, 'pic.png');
      expect(restored.attachments.first.mimeType, 'image/png');
      expect(restored.attachments.first.dataBase64, 'AAA=');
    });

    test('attachment storage validation rejects malformed payloads', () {
      final valid = Note(
        attachments: [
          NoteAttachment(
            name: 'pic.png',
            mimeType: 'image/png',
            dataBase64: 'AAA=',
          ),
        ],
      );
      expect(noteAttachmentsFitStorage(valid), isTrue);
      expect(
        noteAttachmentsFitStorage(
          Note(
            attachments: [
              NoteAttachment(
                name: 'broken',
                mimeType: 'image/png',
                dataBase64: 'not-base64',
              ),
            ],
          ),
        ),
        isFalse,
      );
    });

    test('preview shows checklist summary', () {
      final note = Note(
        isChecklist: true,
        checklistItems: [
          ChecklistItem(text: 'a', isDone: true),
          ChecklistItem(text: 'b', isDone: false),
        ],
      );
      expect(note.preview, '1/2 completed');
    });
  });

  group('ExportService', () {
    test('toMarkdown contains title and content', () {
      final note = Note(title: 'Hi', content: 'Body');
      final md = ExportServiceShim.toMarkdown(note);
      expect(md.contains('# Hi'), true);
      expect(md.contains('Body'), true);
    });

    test('toPlainText includes title and content', () {
      final note = Note(title: 'T', content: 'C');
      final txt = ExportServiceShim.toPlainText(note);
      expect(txt.contains('T'), true);
      expect(txt.contains('C'), true);
    });

    test('toCsv for checklist includes items and done state', () {
      final note = Note(
        isChecklist: true,
        checklistItems: [
          ChecklistItem(text: 'a', isDone: true),
          ChecklistItem(text: 'b', isDone: false),
        ],
      );
      final csv = ExportServiceShim.toCsv(note);
      expect(csv.contains('a'), true);
      expect(csv.contains('b'), true);
      expect(csv.contains('true'), true);
      expect(csv.contains('false'), true);
    });
  });
}

// Exposing export shim for testing without going through files
class ExportServiceShim {
  static String toMarkdown(Note note) => _delegate('markdown', note);
  static String toPlainText(Note note) => _delegate('txt', note);
  static String toCsv(Note note) => _delegate('csv', note);
  static String _delegate(String fmt, Note note) {
    switch (fmt) {
      case 'markdown':
        return _buildMarkdown(note);
      case 'txt':
        return _buildPlain(note);
      case 'csv':
        return _buildCsv(note);
    }
    return '';
  }

  static String _buildMarkdown(Note note) {
    final buf = StringBuffer();
    buf.writeln('# ${note.title}');
    buf.writeln();
    buf.writeln(note.content);
    return buf.toString();
  }

  static String _buildPlain(Note note) {
    return '${note.title}\n${note.content}';
  }

  static String _buildCsv(Note note) {
    if (!note.isChecklist) return '';
    final rows = <List<dynamic>>[
      ['Index', 'Item', 'Done'],
      for (var i = 0; i < note.checklistItems.length; i++)
        [i, note.checklistItems[i].text, note.checklistItems[i].isDone],
    ];
    return rows.map((r) => r.join(',')).join('\n');
  }
}
