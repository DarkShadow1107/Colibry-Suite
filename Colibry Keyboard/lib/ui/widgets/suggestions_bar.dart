import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../services/prediction_service.dart';

class SuggestionsBar extends StatelessWidget {
  const SuggestionsBar({
    super.key,
    required this.suggestions,
    required this.onSuggestionTap,
  });

  final List<PredictionCandidate> suggestions;
  final ValueChanged<PredictionCandidate> onSuggestionTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<KeyboardThemeProvider>().currentTheme;
    final candidates = suggestions.take(3).toList(growable: false);

    return Container(
      height: 50,
      color: theme.suggestionBackground,
      child: Row(
        children: List.generate(3, (index) {
          final candidate = index < candidates.length
              ? candidates[index]
              : const PredictionCandidate(word: '');
          return Expanded(
            child: Row(
              children: [
                if (index > 0)
                  Container(
                    width: 1,
                    height: 24,
                    color: theme.keyBorder.withAlpha(110),
                  ),
                Expanded(
                  child: InkWell(
                    onTap: candidate.word.isEmpty
                        ? null
                        : () => onSuggestionTap(candidate),
                    child: Center(
                      child: Text(
                        candidate.word,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.suggestionText,
                          fontSize: 18,
                          fontWeight: candidate.isCorrection
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
