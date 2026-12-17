class PredictionCandidate {
  const PredictionCandidate({
    required this.word,
    this.isCorrection = false,
    this.isTypedWord = false,
    this.isAutoCorrection = false,
  });

  final String word;
  final bool isCorrection;
  final bool isTypedWord;
  final bool isAutoCorrection;
}

class PredictionService {
  const PredictionService({
    Map<String, int>? frequencies,
    Map<String, List<String>>? context,
  }) : _frequencies = frequencies ?? _defaultFrequencies,
       _context = context ?? _defaultContext;

  final Map<String, int> _frequencies;
  final Map<String, List<String>> _context;

  static const _defaultFrequencies = <String, int>{
    'the': 1000,
    'and': 970,
    'you': 940,
    'for': 910,
    'that': 880,
    'with': 850,
    'this': 830,
    'have': 810,
    'from': 790,
    'your': 770,
    'are': 750,
    'was': 730,
    'not': 710,
    'but': 690,
    'what': 670,
    'all': 650,
    'were': 630,
    'when': 610,
    'can': 590,
    'there': 570,
    'been': 550,
    'has': 530,
    'had': 510,
    'will': 490,
    'would': 470,
    'which': 450,
    'their': 430,
    'time': 410,
    'about': 395,
    'just': 380,
    'like': 365,
    'more': 350,
    'very': 335,
    'come': 320,
    'made': 305,
    'after': 290,
    'also': 275,
    'did': 260,
    'many': 245,
    'before': 230,
    'should': 215,
    'where': 200,
    'then': 190,
    'first': 180,
    'going': 170,
    'still': 160,
    'never': 150,
    'might': 140,
    'hello': 135,
    'world': 130,
    'please': 125,
    'thank': 120,
    'thanks': 118,
    'sorry': 115,
    'help': 112,
    'here': 110,
    'they': 108,
    'know': 106,
    'want': 104,
    'look': 102,
    'think': 100,
    'need': 98,
    'make': 96,
    'take': 94,
    'good': 92,
    'great': 90,
    'sure': 88,
    'only': 86,
    'even': 84,
    'most': 82,
    'well': 80,
    'really': 78,
    'thing': 76,
    'people': 74,
    'today': 72,
    'tomorrow': 70,
    'morning': 68,
    'evening': 66,
    'night': 64,
    'keyboard': 24,
    'colibry': 22,
    'build': 20,
    'create': 19,
    'learn': 18,
    'because': 120,
    'weird': 70,
    'receive': 65,
    'could': 190,
    'how': 185,
    'is': 900,
    'do': 800,
    'i': 780,
    'a': 760,
    'to': 940,
    'in': 920,
    'on': 870,
    'of': 860,
    'be': 840,
    'it': 820,
    'my': 700,
    'me': 680,
    'we': 660,
    'if': 640,
  };

  static const _defaultContext = <String, List<String>>{
    'thank': ['you', 'you'],
    'thanks': ['for', 'again', 'you'],
    'how': ['are', 'do', 'is'],
    'what': ['is', 'do', 'you'],
    'where': ['are', 'is', 'you'],
    'when': ['is', 'will', 'can'],
    'can': ['you', 'we', 'i'],
    'could': ['you', 'we', 'i'],
    'would': ['you', 'be', 'like'],
    'i': ['am', 'will', 'can'],
    'we': ['can', 'are', 'will'],
    'you': ['are', 'can', 'have'],
    'please': ['send', 'let', 'help'],
    'good': ['morning', 'job', 'idea'],
    'very': ['good', 'much', 'well'],
    'going': ['to', 'be', 'home'],
    'want': ['to', 'you', 'more'],
    'need': ['to', 'help', 'a'],
  };

  static const _knownCorrections = <String, String>{
    'teh': 'the',
    'adn': 'and',
    'recieve': 'receive',
    'wierd': 'weird',
    'thier': 'their',
    'becuase': 'because',
    'dont': "don't",
    'cant': "can't",
    'im': "i'm",
    'ive': "i've",
    'youre': "you're",
    'wont': "won't",
  };

  static const _default = PredictionService();

  static List<String> suggestions(String text, {int limit = 3}) =>
      _default.suggest(text, limit: limit);

  static List<PredictionCandidate> candidateSuggestions(
    String text, {
    Set<String> acceptedWords = const {},
    Map<String, int> learnedWords = const {},
    Map<String, Map<String, int>> learnedContext = const {},
  }) => _default.candidates(
    text,
    acceptedWords: acceptedWords,
    learnedWords: learnedWords,
    learnedContext: learnedContext,
  );

  List<String> suggest(String text, {int limit = 3}) {
    if (limit <= 0) return const [];
    final ranked = _rankedWords(text);
    final result = ranked.take(limit).toList();
    return result;
  }

  List<PredictionCandidate> candidates(
    String text, {
    Set<String> acceptedWords = const {},
    Map<String, int> learnedWords = const {},
    Map<String, Map<String, int>> learnedContext = const {},
  }) {
    if (text.isEmpty) return const [];
    final typed = _trailingWord(text);
    final normalized = typed.toLowerCase();
    final contextWords = RegExp(
      r"[\p{L}\p{M}']+",
      unicode: true,
    ).allMatches(text).map((match) => match.group(0)!.toLowerCase()).toList();
    final previous = typed.isEmpty
        ? (contextWords.isEmpty ? '' : contextWords.last)
        : (contextWords.length < 2
              ? ''
              : contextWords[contextWords.length - 2]);
    final ranked = _rankedWords(
      text,
      learnedWords: learnedWords,
      learnedContext: learnedContext,
    ).toList(growable: false);
    final knownWord =
        _frequencies.containsKey(normalized) ||
        learnedWords.containsKey(normalized) ||
        acceptedWords.contains(normalized);
    final correction = normalized.length >= 3 && !knownWord
        ? (_knownCorrections[normalized] ??
              _closestWord(normalized, learnedWords))
        : null;
    final autoCorrection =
        correction != null &&
        _shouldAutoCorrect(
          normalized,
          correction,
          previous,
          learnedWords,
          learnedContext,
        );

    if (correction != null) {
      final alternative = ranked.firstWhere(
        (word) =>
            word.toLowerCase() != correction &&
            word.toLowerCase() != normalized,
        orElse: () => '',
      );
      return [
        PredictionCandidate(word: typed, isTypedWord: true),
        PredictionCandidate(
          word: _matchCase(correction, typed),
          isCorrection: true,
          isAutoCorrection: autoCorrection,
        ),
        PredictionCandidate(word: alternative),
      ];
    }

    final padded = <String>[...ranked.take(3)];
    while (padded.length < 3) {
      padded.add('');
    }
    if (typed.isNotEmpty) {
      final alternatives = padded
          .where((word) => word.toLowerCase() != normalized)
          .take(2)
          .toList();
      while (alternatives.length < 2) {
        alternatives.add('');
      }
      return [
        PredictionCandidate(word: typed, isTypedWord: true),
        PredictionCandidate(word: alternatives[0]),
        PredictionCandidate(word: alternatives[1]),
      ];
    }
    return [
      PredictionCandidate(word: padded[1]),
      PredictionCandidate(word: padded[0]),
      PredictionCandidate(word: padded[2]),
    ];
  }

  Iterable<String> _rankedWords(
    String text, {
    Map<String, int> learnedWords = const {},
    Map<String, Map<String, int>> learnedContext = const {},
  }) {
    final prefix = _trailingWord(text);
    final normalizedPrefix = prefix.toLowerCase();
    final words = RegExp(
      r"[\p{L}\p{M}']+",
      unicode: true,
    ).allMatches(text).map((match) => match.group(0)!.toLowerCase()).toList();
    final contextWords = normalizedPrefix.isEmpty
        ? words
        : words.take(words.length - 1).toList();
    final previous = contextWords.isEmpty ? '' : contextWords.last;
    final scores = <String, double>{};

    for (final entry in _frequencies.entries) {
      if (normalizedPrefix.isEmpty || entry.key.startsWith(normalizedPrefix)) {
        scores[entry.key] =
            entry.value.toDouble() + (normalizedPrefix.isEmpty ? 280 : 420);
      }
    }
    for (final entry in learnedWords.entries) {
      if (normalizedPrefix.isEmpty || entry.key.startsWith(normalizedPrefix)) {
        scores[entry.key] = (scores[entry.key] ?? 0) + entry.value * 34;
      }
    }
    if (normalizedPrefix.isEmpty) {
      final staticWords = _context[previous] ?? const [];
      for (var index = 0; index < staticWords.length; index++) {
        final word = staticWords[index];
        scores[word] = (scores[word] ?? 0) + 860 - index * 70;
      }
      final localWords = learnedContext[previous] ?? const <String, int>{};
      for (final entry in localWords.entries) {
        scores[entry.key] = (scores[entry.key] ?? 0) + entry.value * 160;
      }
    }

    final sorted =
        scores.entries.where((entry) => entry.key != normalizedPrefix).toList()
          ..sort((left, right) {
            final score = right.value.compareTo(left.value);
            return score != 0 ? score : left.key.compareTo(right.key);
          });
    return sorted.map((entry) => _matchCase(entry.key, prefix));
  }

  String? _closestWord(String typed, Map<String, int> learnedWords) {
    final candidates = <String, int>{..._frequencies, ...learnedWords};
    String? best;
    var bestDistance = typed.length <= 4 ? 1 : 2;
    var bestFrequency = -1;
    for (final entry in candidates.entries) {
      if ((entry.key.length - typed.length).abs() > bestDistance) continue;
      final distance = _editDistance(typed, entry.key, bestDistance);
      if (distance > bestDistance) continue;
      if (distance < bestDistance ||
          (distance == bestDistance && entry.value > bestFrequency)) {
        best = entry.key;
        bestDistance = distance;
        bestFrequency = entry.value;
      }
    }
    return best;
  }

  bool _shouldAutoCorrect(
    String typed,
    String correction,
    String previous,
    Map<String, int> learnedWords,
    Map<String, Map<String, int>> learnedContext,
  ) {
    final contextScore = _contextScore(correction, previous, learnedContext);
    if ((learnedWords[typed] ?? 0) > 0 && contextScore < 2) {
      return false;
    }
    final knownTypo = _knownCorrections[typed] == correction;
    final frequency = _frequencies[correction] ?? learnedWords[correction] ?? 0;
    final distance = _editDistance(typed, correction, 2);
    return knownTypo ||
        contextScore >= 2 ||
        (distance <= 1 && frequency >= 500);
  }

  int _contextScore(
    String candidate,
    String previous,
    Map<String, Map<String, int>> learnedContext,
  ) {
    if (previous.isEmpty) return 0;
    return learnedContext[previous]?[candidate] ?? 0;
  }

  static int _editDistance(String left, String right, int ceiling) {
    final matrix = List.generate(
      left.length + 1,
      (_) => List<int>.filled(right.length + 1, 0),
    );
    for (var row = 0; row <= left.length; row++) {
      matrix[row][0] = row;
    }
    for (var column = 0; column <= right.length; column++) {
      matrix[0][column] = column;
    }
    for (var row = 1; row <= left.length; row++) {
      var rowMinimum = matrix[row][0];
      for (var column = 1; column <= right.length; column++) {
        var value = [
          matrix[row - 1][column] + 1,
          matrix[row][column - 1] + 1,
          matrix[row - 1][column - 1] +
              (left[row - 1] == right[column - 1] ? 0 : 1),
        ].reduce((a, b) => a < b ? a : b);
        if (row > 1 &&
            column > 1 &&
            left[row - 1] == right[column - 2] &&
            left[row - 2] == right[column - 1]) {
          value = value < matrix[row - 2][column - 2] + 1
              ? value
              : matrix[row - 2][column - 2] + 1;
        }
        matrix[row][column] = value;
        if (value < rowMinimum) rowMinimum = value;
      }
      if (rowMinimum > ceiling) return ceiling + 1;
    }
    return matrix[left.length][right.length];
  }

  static String _trailingWord(String text) =>
      RegExp(r"([\p{L}\p{M}']+)$", unicode: true).firstMatch(text)?.group(1) ??
      '';

  static String _matchCase(String word, String prefix) {
    if (prefix.isNotEmpty && prefix[0].toUpperCase() == prefix[0]) {
      return word[0].toUpperCase() + word.substring(1);
    }
    return word;
  }
}
