import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/keyboard_theme.dart';
import '../../providers/theme_provider.dart';
import '../../services/prediction_service.dart';
import '../../services/text_editing.dart';
import 'emoji_picker_widget.dart';
import 'suggestions_bar.dart';

final _sentenceBoundaryPattern = RegExp(r'[.!?\n]$');
final _currentWordPattern = RegExp(r"([\p{L}\p{M}']+)$", unicode: true);
final _wordTokenPattern = RegExp(r"[\p{L}\p{M}']+", unicode: true);

class KeyboardWidget extends StatefulWidget {
  final TextEditingController? textController;
  final bool predictionsEnabled;
  final bool showNumberRow;
  final bool vibrateOnPress;
  final bool soundOnPress;
  final bool autoCapitalize;
  final String autocorrectMode;
  final bool popupOnKeyPress;
  final String oneHandedMode;
  final int verticalOffset;

  const KeyboardWidget({
    super.key,
    this.textController,
    this.predictionsEnabled = true,
    this.showNumberRow = true,
    this.vibrateOnPress = true,
    this.soundOnPress = false,
    this.autoCapitalize = true,
    this.autocorrectMode = 'apply',
    this.popupOnKeyPress = true,
    this.oneHandedMode = 'none',
    this.verticalOffset = 0,
  });

  @override
  State<KeyboardWidget> createState() => _KeyboardWidgetState();
}

class _KeyboardWidgetState extends State<KeyboardWidget> {
  late final VoidCallback _controllerListener;
  List<PredictionCandidate> _suggestions = const [];
  final _suggestionsNotifier = ValueNotifier<List<PredictionCandidate>>(
    const [],
  );
  final _observedWords = <String, int>{};
  final _learnedNext = <String, Map<String, int>>{};
  _AutoCorrection? _lastCorrection;
  MethodChannel? _nativeChannel;
  bool _nativeSyncing = false;
  int? _nativeRowCount;
  bool _nativeEmojiMode = false;
  bool _nativeQuickSettingsVisible = false;
  bool _shiftOn = false;
  bool _capsLock = false;
  bool _symbolsMode = false;
  bool _extendedSymbols = false;
  bool _emojiMode = false;
  int? _lastShiftTap;
  Timer? _backspaceTimer;
  Timer? _suggestionTimer;
  String _suggestionSourceText = '';

  @override
  void initState() {
    super.initState();
    _controllerListener = _refreshSuggestions;
    _suggestionSourceText = _beforeCursor();
    _suggestions = defaultTargetPlatform == TargetPlatform.android
        ? const []
        : _buildSuggestions();
    _suggestionsNotifier.value = _suggestions;
    widget.textController?.addListener(_controllerListener);
  }

  @override
  void didUpdateWidget(covariant KeyboardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showNumberRow != widget.showNumberRow) _nativeRowCount = null;
    if (oldWidget.predictionsEnabled != widget.predictionsEnabled ||
        oldWidget.autoCapitalize != widget.autoCapitalize ||
        oldWidget.autocorrectMode != widget.autocorrectMode) {
      _refreshSuggestions();
    }
    if (oldWidget.textController != widget.textController) {
      oldWidget.textController?.removeListener(_controllerListener);
      widget.textController?.addListener(_controllerListener);
      _refreshSuggestions();
    }
  }

  @override
  void dispose() {
    widget.textController?.removeListener(_controllerListener);
    _backspaceTimer?.cancel();
    _suggestionTimer?.cancel();
    _suggestionsNotifier.dispose();
    _nativeChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _refreshSuggestions() {
    if (!mounted || _nativeSyncing) return;
    _suggestionTimer?.cancel();
    _suggestionTimer = Timer(Duration.zero, () {
      _suggestionTimer = null;
      if (!mounted || _nativeSyncing) return;
      final sourceText = _beforeCursor();
      _suggestionSourceText = sourceText;
      if (defaultTargetPlatform != TargetPlatform.android) {
        _suggestions = _buildSuggestions();
        _suggestionsNotifier.value = _suggestions;
      }
      _syncNativeText();
    });
  }

  Future<void> _syncNativeTextSafely(
    MethodChannel channel,
    String text,
    int selection,
  ) async {
    try {
      await channel.invokeMethod<void>('setText', <String, Object>{
        'text': text,
        'selection': selection,
      });
    } catch (_) {
      // The native preview can be disposed while Flutter is still emitting
      // controller updates. Treat that race as a normal lifecycle event.
    }
  }

  void _syncNativeText() {
    if (_nativeSyncing) return;
    final channel = _nativeChannel;
    final controller = widget.textController;
    if (channel == null || controller == null) return;
    final selection = controller.selection;
    final position = selection.isValid
        ? selection.baseOffset.clamp(0, controller.text.length).toInt()
        : controller.text.length;
    unawaited(_syncNativeTextSafely(channel, controller.text, position));
  }

  void _onNativeViewCreated(int id) {
    _nativeRowCount = null;
    _nativeEmojiMode = false;
    _nativeQuickSettingsVisible = false;
    final channel = MethodChannel('zenith_keyboard_preview_$id');
    _nativeChannel = channel;
    channel.setMethodCallHandler((call) async {
      final values = call.arguments as Map<Object?, Object?>?;
      switch (call.method) {
        case 'textChanged':
          final value = values?['text'] as String? ?? '';
          final position =
              (values?['selection'] as num?)?.toInt() ?? value.length;
          final controller = widget.textController;
          if (controller != null && mounted) {
            _nativeSyncing = true;
            controller.value = TextEditingValue(
              text: value,
              selection: TextSelection.collapsed(
                offset: position.clamp(0, value.length).toInt(),
              ),
            );
            _nativeSyncing = false;
          }
          return;
        case 'layoutChanged':
          final rows = (values?['rowCount'] as num?)?.toInt();
          final isEmoji = values?['emojiMode'] as bool? ?? false;
          final quickSettings =
              values?['quickSettingsVisible'] as bool? ?? false;
          if (rows != null && mounted) {
            setState(() {
              _nativeRowCount = rows;
              _nativeEmojiMode = isEmoji;
              _nativeQuickSettingsVisible = quickSettings;
            });
          }
          return;
        default:
          return;
      }
    });
    _syncNativeText();
  }

  int _cursorPosition(TextEditingController controller) {
    final selection = controller.selection;
    return selection.isValid && selection.start >= 0
        ? selection.start.clamp(0, controller.text.length).toInt()
        : controller.text.length;
  }

  String _beforeCursor() {
    final controller = widget.textController;
    if (controller == null) return '';
    return controller.text.substring(0, _cursorPosition(controller));
  }

  bool _shouldCapitalize() {
    if (!widget.autoCapitalize) return false;
    final before = _beforeCursor().trimRight();
    return before.isEmpty || _sentenceBoundaryPattern.hasMatch(before);
  }

  List<PredictionCandidate> _buildSuggestions() {
    if (!widget.predictionsEnabled || _emojiMode || _symbolsMode) {
      return const [];
    }
    final accepted = _observedWords.entries
        .where((entry) => entry.value >= 3)
        .map((entry) => entry.key)
        .toSet();
    return PredictionService.candidateSuggestions(
      _beforeCursor(),
      acceptedWords: accepted,
      learnedWords: _observedWords,
      learnedContext: _learnedNext,
    );
  }

  void _insertText(String value) {
    final controller = widget.textController;
    if (controller == null || value.isEmpty) return;
    _lastCorrection = null;
    final selection = controller.selection;
    final start = _cursorPosition(controller);
    final end = selection.isValid && selection.end != selection.start
        ? selection.end.clamp(0, controller.text.length).toInt()
        : start;
    final text =
        controller.text.substring(0, start) +
        value +
        controller.text.substring(end);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
  }

  String _currentWord(String text) =>
      _currentWordPattern.firstMatch(text)?.group(1) ?? '';

  void _replaceCurrentWord(String replacement, {bool rejected = false}) {
    final controller = widget.textController;
    if (controller == null || replacement.isEmpty) return;
    final caret = _cursorPosition(controller);
    final before = controller.text.substring(0, caret);
    final current = _currentWord(before);
    final match = _currentWordPattern.firstMatch(before);
    final start = match?.start ?? before.length;
    final context = _previousWords(before, current);
    final inserted = '$replacement ';
    controller.value = TextEditingValue(
      text:
          before.substring(0, start) +
          inserted +
          controller.text.substring(caret),
      selection: TextSelection.collapsed(offset: start + inserted.length),
    );
    _recordWord(
      rejected && current.isNotEmpty ? current : replacement,
      context: context,
    );
  }

  void _insertSpace() {
    final before = _beforeCursor();
    if (before.endsWith(' ')) {
      _deleteBackward();
      _insertText('. ');
      return;
    }
    final current = _currentWord(before);
    final best = _suggestionSourceText == before && _suggestions.length > 1
        ? _suggestions[1]
        : null;
    if (widget.autocorrectMode == 'apply' &&
        current.isNotEmpty &&
        best?.isCorrection == true &&
        best?.isAutoCorrection == true) {
      _replaceCurrentWord(best!.word);
      _lastCorrection = _AutoCorrection(
        original: current,
        replacement: best.word,
      );
      return;
    }
    if (current.isNotEmpty) {
      _recordWord(current, context: _previousWords(before, current));
    }
    _insertText(' ');
  }

  List<String> _previousWords(String text, String current) {
    final words = _wordTokenPattern
        .allMatches(text)
        .map((match) => match.group(0)!)
        .toList();
    final withoutCurrent =
        words.isNotEmpty && words.last.toLowerCase() == current.toLowerCase()
        ? words.sublist(0, words.length - 1)
        : words;
    return withoutCurrent.reversed.take(2).toList(growable: false);
  }

  void _recordWord(String word, {List<String> context = const []}) {
    final normalized = word.toLowerCase();
    if (normalized.length < 2) return;
    _observedWords[normalized] = (_observedWords[normalized] ?? 0) + 1;
    if (context.isEmpty) return;
    final next = _learnedNext.putIfAbsent(
      context.first.toLowerCase(),
      () => <String, int>{},
    );
    next[normalized] = (next[normalized] ?? 0) + 1;
  }

  void _deleteBackward() {
    final controller = widget.textController;
    if (controller == null) return;
    final selection = controller.selection;
    if (selection.isValid && selection.start != selection.end) {
      _lastCorrection = null;
      controller.value = deletePreviousCharacter(controller.value);
      return;
    }
    final caret = _cursorPosition(controller);
    final before = controller.text.substring(0, caret);
    final correction = _lastCorrection;
    if (correction != null && before.endsWith('${correction.replacement} ')) {
      final context = _previousWords(before, correction.replacement);
      final removeCount = correction.replacement.length + 1;
      final start = caret - removeCount;
      if (start >= 0) {
        controller.value = TextEditingValue(
          text:
              controller.text.substring(0, start) +
              correction.original +
              controller.text.substring(caret),
          selection: TextSelection.collapsed(
            offset: start + correction.original.length,
          ),
        );
        _recordWord(correction.original, context: context);
        _lastCorrection = null;
        return;
      }
    }
    _lastCorrection = null;
    controller.value = deletePreviousCharacter(controller.value);
  }

  void _startBackspaceRepeat() {
    _backspaceTimer?.cancel();
    _backspaceTimer = Timer.periodic(
      const Duration(milliseconds: 65),
      (_) => _deleteBackward(),
    );
  }

  void _stopBackspaceRepeat() {
    _backspaceTimer?.cancel();
    _backspaceTimer = null;
  }

  void _tapLetter(String label) {
    _insertText(_displayLabel(label));
    if (_shiftOn && !_capsLock && mounted) {
      setState(() => _shiftOn = false);
    }
  }

  String _displayLabel(String label) {
    if (label.length != 1 || _symbolsMode) return label;
    final code = label.codeUnitAt(0);
    if (code < 97 || code > 122) return label;
    return (_shiftOn || _capsLock || _shouldCapitalize())
        ? label.toUpperCase()
        : label;
  }

  void _tapShift() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_lastShiftTap != null && now - _lastShiftTap! < 300) {
      setState(() {
        _capsLock = !_capsLock;
        _shiftOn = _capsLock;
      });
    } else {
      setState(() {
        _shiftOn = !_shiftOn;
        _capsLock = false;
      });
    }
    _lastShiftTap = now;
  }

  void _toggleSymbols() {
    setState(() {
      _symbolsMode = !_symbolsMode;
      _extendedSymbols = false;
      _emojiMode = false;
      _shiftOn = false;
      _capsLock = false;
    });
  }

  void _toggleEmoji() {
    setState(() {
      _emojiMode = !_emojiMode;
      if (_emojiMode) {
        _symbolsMode = false;
        _extendedSymbols = false;
        _shiftOn = false;
        _capsLock = false;
      }
    });
  }

  void _acceptSuggestion(PredictionCandidate candidate) {
    _replaceCurrentWord(candidate.word, rejected: candidate.isTypedWord);
    _lastCorrection = null;
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<KeyboardThemeProvider>();
    final theme = themeProvider.currentTheme;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return _nativePreview(theme, themeProvider.gradientsEnabled);
    }
    final rows = _rows();
    final alignment = switch (widget.oneHandedMode) {
      'left' => Alignment.centerLeft,
      'right' => Alignment.centerRight,
      _ => Alignment.center,
    };
    return Padding(
      padding: EdgeInsets.only(bottom: 35 + widget.verticalOffset.toDouble()),
      child: RepaintBoundary(
        child: Container(
          decoration: BoxDecoration(
            color: theme.keyboardBackground,
            gradient: themeProvider.gradientsEnabled
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.resolvedGradientStart,
                      theme.resolvedGradientEnd,
                    ],
                  )
                : null,
            border: Border(top: BorderSide(color: theme.keyBorder, width: 0.5)),
          ),
          child: Align(
            alignment: alignment,
            child: FractionallySizedBox(
              widthFactor: widget.oneHandedMode == 'none' ? 1 : 0.86,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_emojiMode) _topStrip(theme),
                  if (_emojiMode) ...[
                    SizedBox(
                      height: 224,
                      child: EmojiPickerWidget(onEmojiSelected: _insertText),
                    ),
                    _emojiModeBar(theme),
                  ] else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: rows.asMap().entries.map((entry) {
                          final rowIndex = entry.key;
                          final row = entry.value;
                          final sideInset =
                              (!_symbolsMode &&
                                  rowIndex == (widget.showNumberRow ? 2 : 1)) ||
                              (_symbolsMode && rowIndex == 1);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (sideInset) const Spacer(flex: 5),
                                ...row.map(_buildKey),
                                if (sideInset) const Spacer(flex: 5),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKey(_KeyDef key) {
    if (key.isSpace) {
      return _KeyBtn(
        label: 'English',
        flex: key.flex,
        height: 47,
        isSpace: true,
        isFunction: true,
        vibrate: widget.vibrateOnPress,
        sound: widget.soundOnPress,
        onTap: _insertSpace,
        onLongPress: () => _insertText('. '),
      );
    }
    if (key.isFunction) {
      return _KeyBtn(
        label: key.label == '⇧' && _capsLock ? '⇪' : key.label,
        icon: _iconForFunctionKey(key.label),
        flex: key.flex,
        height: 47,
        isFunction: true,
        vibrate: widget.vibrateOnPress,
        sound: widget.soundOnPress,
        onTap: key.onTap == null ? null : () => key.onTap!(this),
        onLongPress: key.onLongPress == null
            ? null
            : () => key.onLongPress!(this),
        onLongPressEnd: _stopBackspaceRepeat,
      );
    }
    return _KeyBtn(
      label: _displayLabel(key.label),
      flex: key.flex,
      height: 47,
      showPopup: widget.popupOnKeyPress,
      vibrate: widget.vibrateOnPress,
      sound: widget.soundOnPress,
      onTap: () => _tapLetter(key.label),
      onLongPress: key.longPressLabel == null
          ? null
          : () => _insertText(key.longPressLabel!),
    );
  }

  Widget _emojiModeBar(KeyboardThemeData theme) => Container(
    height: 48,
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: theme.keyBorder.withAlpha(80), width: 0.5),
      ),
    ),
    child: Row(
      children: [
        _KeyBtn(
          label: 'ABC',
          flex: 15,
          height: 42,
          isFunction: true,
          vibrate: widget.vibrateOnPress,
          sound: widget.soundOnPress,
          onTap: _toggleEmoji,
        ),
        const Spacer(flex: 70),
        _KeyBtn(
          label: '',
          icon: Icons.backspace_rounded,
          flex: 15,
          height: 42,
          isFunction: true,
          vibrate: widget.vibrateOnPress,
          sound: widget.soundOnPress,
          onTap: _deleteBackward,
          onLongPress: _startBackspaceRepeat,
          onLongPressEnd: _stopBackspaceRepeat,
        ),
      ],
    ),
  );

  Widget _topStrip(KeyboardThemeData theme) => Container(
    height: 48,
    color: theme.suggestionBackground,
    padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
    child: Row(
      children: [
        _topStripAction(
          icon: Icons.apps_rounded,
          label: 'Keyboard tools',
          theme: theme,
        ),
        Expanded(
          child: ValueListenableBuilder<List<PredictionCandidate>>(
            valueListenable: _suggestionsNotifier,
            builder: (_, suggestions, _) => SuggestionsBar(
              suggestions: suggestions,
              onSuggestionTap: _acceptSuggestion,
            ),
          ),
        ),
        _topStripAction(
          icon: Icons.mic_none_rounded,
          label: 'Voice typing',
          theme: theme,
          circular: true,
        ),
      ],
    ),
  );

  Widget _topStripAction({
    required IconData icon,
    required String label,
    required KeyboardThemeData theme,
    bool circular = false,
  }) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      radius: 24,
      onTap: _feedback,
      child: Container(
        width: 48,
        height: 48,
        decoration: circular
            ? BoxDecoration(
                color: theme.functionKeyBackground,
                shape: BoxShape.circle,
              )
            : null,
        child: Icon(icon, color: theme.functionKeyText, size: 25),
      ),
    ),
  );

  void _feedback() {
    if (widget.vibrateOnPress) {
      unawaited(HapticFeedback.selectionClick());
    }
    if (widget.soundOnPress) {
      unawaited(SystemSound.play(SystemSoundType.click));
    }
  }

  IconData? _iconForFunctionKey(String label) => switch (label) {
    '⇧' || '⇪' => Icons.keyboard_arrow_up_rounded,
    '⌫' => Icons.backspace_rounded,
    '☺' => Icons.emoji_emotions_outlined,
    '↵' || '⏎' => Icons.keyboard_return_rounded,
    _ => null,
  };

  List<List<_KeyDef>> _rows() {
    if (_symbolsMode) {
      if (_extendedSymbols) {
        return [
          [
            const _KeyDef('\u007e'),
            const _KeyDef('\u0060'),
            const _KeyDef('|'),
            const _KeyDef('·'),
            const _KeyDef('√'),
            const _KeyDef('π'),
            const _KeyDef('÷'),
            const _KeyDef('×'),
            const _KeyDef('§'),
            const _KeyDef('Δ'),
          ],
          [
            const _KeyDef('£'),
            const _KeyDef('Φ'),
            const _KeyDef('€'),
            const _KeyDef('¥'),
            const _KeyDef('^'),
            const _KeyDef('°'),
            const _KeyDef('='),
            const _KeyDef('{'),
            const _KeyDef('}'),
            const _KeyDef('\u005c'),
          ],
          [
            _KeyDef.fn(
              '?123',
              flex: 15,
              onTap: (state) => state._toggleExtendedSymbols(),
            ),
            const _KeyDef('%'),
            const _KeyDef('©'),
            const _KeyDef('®'),
            const _KeyDef('™'),
            const _KeyDef('✓'),
            const _KeyDef('['),
            const _KeyDef(']'),
            _KeyDef.fn(
              '⌫',
              flex: 15,
              onTap: (state) => state._deleteBackward(),
              onLongPress: (state) => state._startBackspaceRepeat(),
            ),
          ],
          [
            _KeyDef.fn(
              'ABC',
              flex: 15,
              onTap: (state) => state._toggleSymbols(),
            ),
            const _KeyDef('<'),
            _KeyDef.fn(
              '1234',
              onTap: (state) => state._toggleExtendedSymbols(),
            ),
            const _KeyDef.space(flex: 40, longPressLabel: '.'),
            const _KeyDef('>'),
            _KeyDef.fn(
              '↵',
              flex: 15,
              onTap: (state) => state._insertText('\n'),
            ),
          ],
        ];
      }
      return [
        List.generate(10, (index) => _KeyDef((index + 1).toString())),
        [
          '@',
          '#',
          r'$',
          '_',
          '&',
          '-',
          '+',
          '(',
          ')',
          '/',
        ].map(_KeyDef.new).toList(),
        [
          _KeyDef.fn(
            r'=\<',
            flex: 15,
            onTap: (state) => state._toggleExtendedSymbols(),
          ),
          const _KeyDef('*'),
          const _KeyDef('"'),
          const _KeyDef("'"),
          const _KeyDef(':'),
          const _KeyDef(';'),
          const _KeyDef('!'),
          const _KeyDef('?'),
          _KeyDef.fn(
            '⌫',
            flex: 15,
            onTap: (state) => state._deleteBackward(),
            onLongPress: (state) => state._startBackspaceRepeat(),
          ),
        ],
        [
          _KeyDef.fn('ABC', flex: 15, onTap: (state) => state._toggleSymbols()),
          const _KeyDef(','),
          _KeyDef.fn('1234', onTap: (state) => state._toggleExtendedSymbols()),
          const _KeyDef.space(flex: 40, longPressLabel: '.'),
          const _KeyDef('='),
          const _KeyDef('.'),
          _KeyDef.fn('↵', flex: 15, onTap: (state) => state._insertText('\n')),
        ],
      ];
    }
    return [
      if (widget.showNumberRow)
        List.generate(10, (index) => _KeyDef((index + 1).toString())),
      'qwertyuiop'.split('').map(_KeyDef.new).toList(),
      'asdfghjkl'.split('').map(_KeyDef.new).toList(),
      [
        _KeyDef.fn('⇧', flex: 15, onTap: (state) => state._tapShift()),
        ...'zxcvbnm'.split('').map(_KeyDef.new),
        _KeyDef.fn(
          '⌫',
          flex: 15,
          onTap: (state) => state._deleteBackward(),
          onLongPress: (state) => state._startBackspaceRepeat(),
        ),
      ],
      [
        _KeyDef.fn('?123', flex: 15, onTap: (state) => state._toggleSymbols()),
        const _KeyDef(',', longPressLabel: '!'),
        _KeyDef.fn('☺', onTap: (state) => state._toggleEmoji()),
        const _KeyDef.space(flex: 40, longPressLabel: '.'),
        const _KeyDef('.', longPressLabel: '?'),
        _KeyDef.fn('↵', flex: 15, onTap: (state) => state._insertText('\n')),
      ],
    ];
  }

  void _toggleExtendedSymbols() {
    setState(() {
      _symbolsMode = true;
      _extendedSymbols = !_extendedSymbols;
      _emojiMode = false;
      _shiftOn = false;
      _capsLock = false;
    });
  }

  Widget _nativePreview(KeyboardThemeData theme, bool gradientsEnabled) {
    final defaultRows = widget.showNumberRow ? 5 : 4;
    final rowCount = _nativeRowCount ?? defaultRows;
    final height = _nativeEmojiMode
        ? 224.0 + 48.0 + 35.0 + widget.verticalOffset
        : 50.0 +
              rowCount * 55.0 +
              (_nativeQuickSettingsVisible ? 52.0 : 0.0) +
              35.0 +
              widget.verticalOffset;
    final controller = widget.textController;
    final params = <String, Object?>{
      'bg': theme.keyboardBackground.toARGB32(),
      'keyBg': theme.keyBackground.toARGB32(),
      'keyBgPressed': theme.keyBackgroundPressed.toARGB32(),
      'funcBg': theme.functionKeyBackground.toARGB32(),
      'keyBorder': theme.keyBorder.toARGB32(),
      'text': theme.keyText.toARGB32(),
      'funcText': theme.functionKeyText.toARGB32(),
      'accent': theme.accentColor.toARGB32(),
      'suggestBg': theme.suggestionBackground.toARGB32(),
      'suggestionText': theme.suggestionText.toARGB32(),
      'popupBg': theme.keyPopupBackground.toARGB32(),
      'popupText': theme.keyPopupText.toARGB32(),
      'gradientStart': theme.resolvedGradientStart.toARGB32(),
      'gradientEnd': theme.resolvedGradientEnd.toARGB32(),
      'gradientHighlight': theme.resolvedGradientHighlight.toARGB32(),
      'gradientHighlight2': theme.resolvedGradientHighlightSecondary.toARGB32(),
      'gradientAngle': theme.gradientAngle.round(),
      'gradientEnabled': gradientsEnabled,
      'languageTag': 'en-US',
      'vibrate': widget.vibrateOnPress,
      'sound': widget.soundOnPress,
      'popup': widget.popupOnKeyPress,
      'predictions': widget.predictionsEnabled,
      'autoCorrectMode': widget.autocorrectMode,
      'numberRow': widget.showNumberRow,
      'oneHandedMode': widget.oneHandedMode,
      'verticalOffset': widget.verticalOffset,
      'initialText': controller?.text ?? '',
      'selection': controller?.selection.isValid == true
          ? _cursorPosition(controller!)
          : controller?.text.length ?? 0,
    };
    return SizedBox(
      height: height,
      child: AndroidView(
        key: ValueKey(
          'native-${theme.id}-${widget.showNumberRow}-${widget.oneHandedMode}-${widget.verticalOffset}-${widget.predictionsEnabled}-${widget.autocorrectMode}-${widget.vibrateOnPress}-${widget.soundOnPress}-${widget.popupOnKeyPress}',
        ),
        viewType: 'zenith_keyboard_preview',
        layoutDirection: TextDirection.ltr,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onNativeViewCreated,
      ),
    );
  }
}

class _KeyDef {
  final String label;
  final String? longPressLabel;
  final bool isFunction;
  final bool isSpace;
  final int flex;
  final void Function(_KeyboardWidgetState)? onTap;
  final void Function(_KeyboardWidgetState)? onLongPress;

  const _KeyDef(this.label, {this.longPressLabel})
    : isFunction = false,
      isSpace = false,
      flex = 10,
      onTap = null,
      onLongPress = null;

  const _KeyDef.fn(
    this.label, {
    this.flex = 10,
    required this.onTap,
    this.onLongPress,
  }) : longPressLabel = null,
       isFunction = true,
       isSpace = false;

  const _KeyDef.space({this.longPressLabel, this.flex = 60})
    : label = '',
      isFunction = true,
      isSpace = true,
      onTap = null,
      onLongPress = null;
}

class _KeyBtn extends StatefulWidget {
  final String label;
  final int flex;
  final double height;
  final bool isSpace;
  final bool isFunction;
  final bool showPopup;
  final IconData? icon;
  final bool vibrate;
  final bool sound;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onLongPressEnd;

  const _KeyBtn({
    required this.label,
    this.flex = 10,
    this.height = 46,
    this.isSpace = false,
    this.isFunction = false,
    this.showPopup = false,
    this.icon,
    this.vibrate = true,
    this.sound = false,
    this.onTap,
    this.onLongPress,
    this.onLongPressEnd,
  });

  @override
  State<_KeyBtn> createState() => _KeyBtnState();
}

class _KeyBtnState extends State<_KeyBtn> with SingleTickerProviderStateMixin {
  bool _pressed = false;
  bool _longPressHandled = false;
  late final AnimationController _popupController;
  late final Animation<double> _popupAnimation;

  @override
  void initState() {
    super.initState();
    _popupController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _popupAnimation = CurvedAnimation(
      parent: _popupController,
      curve: Curves.fastOutSlowIn,
    );
  }

  @override
  void dispose() {
    _popupController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    setState(() {
      _pressed = true;
      _longPressHandled = false;
    });
    if (widget.vibrate) unawaited(HapticFeedback.selectionClick());
    if (widget.sound) unawaited(SystemSound.play(SystemSoundType.click));
    if (widget.showPopup && widget.label.isNotEmpty) {
      unawaited(_popupController.forward());
    }
  }

  void _onTapUp(TapUpDetails details) {
    final shouldTap = !_longPressHandled;
    setState(() {
      _pressed = false;
      _longPressHandled = false;
    });
    if (widget.showPopup) unawaited(_popupController.reverse());
    widget.onLongPressEnd?.call();
    if (shouldTap) widget.onTap?.call();
  }

  void _onTapCancel() {
    setState(() {
      _pressed = false;
      _longPressHandled = false;
    });
    if (widget.showPopup) unawaited(_popupController.reverse());
    widget.onLongPressEnd?.call();
  }

  void _onLongPress() {
    _longPressHandled = true;
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<KeyboardThemeProvider>().currentTheme;
    final background = _pressed
        ? (widget.isFunction
              ? theme.functionKeyBackground.withAlpha(230)
              : theme.keyBackgroundPressed)
        : (widget.isFunction
              ? theme.functionKeyBackground
              : theme.keyBackground);
    final foreground = widget.isFunction
        ? theme.functionKeyText
        : theme.keyText;
    final keyContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: GestureDetector(
        onTapDown: _onTapDown,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        onLongPress: widget.onLongPress == null ? null : _onLongPress,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 80),
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(
                widget.isSpace || (widget.isFunction && widget.flex >= 15)
                    ? widget.height / 2
                    : 13,
              ),
              border: Border.all(
                color: _pressed
                    ? theme.accentColor.withAlpha(120)
                    : theme.keyBorder,
                width: _pressed ? 1.2 : 0.5,
              ),
              boxShadow: _pressed
                  ? const []
                  : [
                      BoxShadow(
                        color: Colors.black.withAlpha(28),
                        blurRadius: 1,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
            child: Center(
              child: widget.icon != null
                  ? Icon(widget.icon, color: foreground, size: 24)
                  : widget.isSpace
                  ? Text(
                      widget.label,
                      style: TextStyle(
                        color: foreground.withAlpha(165),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.25,
                      ),
                    )
                  : Text(
                      widget.label,
                      style: TextStyle(
                        color: foreground,
                        fontSize: widget.isFunction ? 19 : 23,
                        fontWeight: widget.isFunction
                            ? FontWeight.w600
                            : FontWeight.w400,
                        letterSpacing: widget.isFunction ? 0 : 0.2,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    final semanticLabel = widget.isSpace ? 'Space' : widget.label;
    final semanticContent = Semantics(
      button: true,
      label: semanticLabel,
      child: keyContent,
    );
    if (!widget.showPopup || widget.label.isEmpty) {
      return Expanded(flex: widget.flex, child: semanticContent);
    }
    return Expanded(
      flex: widget.flex,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          semanticContent,
          if (_pressed || _popupController.isAnimating)
            Positioned(
              bottom: widget.height + 8,
              left: 0,
              right: 0,
              child: FadeTransition(
                opacity: _popupAnimation,
                child: ScaleTransition(
                  scale: _popupAnimation,
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: theme.keyPopupBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: theme.accentColor.withAlpha(100),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(60),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      widget.label,
                      style: TextStyle(
                        color: theme.keyPopupText,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AutoCorrection {
  const _AutoCorrection({required this.original, required this.replacement});

  final String original;
  final String replacement;
}
