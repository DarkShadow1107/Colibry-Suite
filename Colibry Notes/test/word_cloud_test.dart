import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_notes/utils/word_cloud.dart';
import 'package:zenith_notes/models/note.dart';

void main() {
  test('WordCloudBuilder extracts top words and ignores stopwords', () {
    final notes = [
      Note(
        title: 'Flutter',
        content:
            'Flutter is great. Flutter is fast. The quick brown fox jumps over the lazy dog.',
      ),
      Note(title: 'Dart', content: 'Dart and Flutter together.'),
    ];
    final entries = WordCloudBuilder.build(notes);
    expect(entries.isNotEmpty, true);
    final words = entries.map((e) => e.word).toSet();
    expect(words.contains('flutter'), true);
    expect(words.contains('the'), false);
    expect(words.contains('and'), false);
    expect(words.contains('is'), false);
  });
}
