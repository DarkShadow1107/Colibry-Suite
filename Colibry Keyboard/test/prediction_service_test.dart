import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_keyboard/services/prediction_service.dart';

void main() {
  test('uses context for next-word suggestions', () {
    expect(PredictionService.suggestions('thank '), contains('you'));
  });

  test('completes a partially typed word', () {
    expect(PredictionService.suggestions('key'), contains('keyboard'));
  });

  test('supports an isolated prediction model for deterministic tests', () {
    const service = PredictionService(
      frequencies: {'zen': 10, 'zero': 8},
      context: {
        'say': ['zen'],
      },
    );

    expect(service.suggest('say '), ['zen', 'zero']);
  });

  test('puts a spelling correction in the center and marks it boldable', () {
    final candidates = PredictionService.candidateSuggestions('teh');

    expect(candidates[0].word, 'teh');
    expect(candidates[1].word, 'the');
    expect(candidates[1].isCorrection, isTrue);
  });

  test('does not correct words accepted by the personal dictionary', () {
    final candidates = PredictionService.candidateSuggestions(
      'teh',
      acceptedWords: {'teh'},
    );

    expect(candidates.any((candidate) => candidate.isCorrection), isFalse);
  });
  test('handles Unicode prefixes and non-positive limits safely', () {
    expect(PredictionService.suggestions('é', limit: 0), isEmpty);
    expect(PredictionService.suggestions(''), hasLength(3));
  });
}
