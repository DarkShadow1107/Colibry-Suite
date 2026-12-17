import '../models/note.dart';

class WordCloudEntry {
  final String word;
  final int count;
  final double weight;

  const WordCloudEntry(this.word, this.count, this.weight);
}

class WordCloudBuilder {
  static const _stopWords = {
    'the',
    'a',
    'an',
    'and',
    'or',
    'but',
    'in',
    'on',
    'at',
    'to',
    'for',
    'of',
    'with',
    'by',
    'is',
    'are',
    'was',
    'were',
    'be',
    'been',
    'being',
    'have',
    'has',
    'had',
    'do',
    'does',
    'did',
    'will',
    'would',
    'could',
    'should',
    'may',
    'might',
    'must',
    'can',
    'this',
    'that',
    'these',
    'those',
    'i',
    'you',
    'he',
    'she',
    'it',
    'we',
    'they',
    'me',
    'him',
    'her',
    'us',
    'them',
    'my',
    'your',
    'his',
    'its',
    'our',
    'their',
    'as',
    'if',
    'not',
    'no',
    'so',
    'than',
    'then',
    'when',
    'where',
    'why',
    'how',
    'all',
    'any',
    'each',
    'some',
    'one',
    'two',
    'three',
    'from',
    'about',
    'into',
    'over',
    'after',
    'before',
    'up',
    'down',
    'out',
    'off',
    'just',
    'only',
    'also',
    'more',
    'most',
    'very',
    'too',
    'here',
    'there',
    'am',
    'what',
    'which',
    'who',
    'whom',
    'whose',
    'until',
    'while',
    'because',
    'since',
    'through',
    'during',
    'above',
    'below',
    'between',
    'against',
    'without',
    'within',
  };

  static List<WordCloudEntry> build(List<Note> notes, {int maxWords = 60}) {
    final counts = <String, int>{};
    for (final note in notes) {
      if (note.isTrashed) continue;
      final texts = <String>[
        note.title,
        if (!note.isChecklist) note.content,
        for (final item in note.checklistItems) item.text,
        ...note.labels,
      ];
      for (final t in texts) {
        for (final raw in t.toLowerCase().split(RegExp(r'[^a-z0-9]+'))) {
          if (raw.isEmpty) continue;
          if (raw.length < 3) continue;
          if (_stopWords.contains(raw)) continue;
          if (RegExp(r'^\d+$').hasMatch(raw)) continue;
          counts[raw] = (counts[raw] ?? 0) + 1;
        }
      }
    }
    if (counts.isEmpty) return const [];
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(maxWords).toList();
    final maxCount = top.first.value;
    return top
        .map(
          (e) =>
              WordCloudEntry(e.key, e.value, 0.4 + 0.6 * (e.value / maxCount)),
        )
        .toList();
  }
}
