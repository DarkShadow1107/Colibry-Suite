import 'note.dart';

/// Words may occur in different fields. Quoted phrases stay together.
class NoteQuery {
  NoteQuery(String input)
    : terms = RegExp(r'"([^"]+)"|[^\s"]+')
          .allMatches(input.toLowerCase())
          .map((m) => (m[1] ?? m[0]!).trim())
          .where((s) => s.isNotEmpty)
          .toSet();

  final Set<String> terms;

  bool matches(Note note) {
    if (terms.isEmpty) return true;
    final title = note.title.toLowerCase();
    if (terms.every(title.contains)) return true;
    final text = [
      title,
      note.content,
      ...note.labels,
      for (final item in note.checklistItems) item.text,
      for (final file in note.attachments) file.name,
    ].join('\n').toLowerCase();
    return terms.every(text.contains);
  }
}
