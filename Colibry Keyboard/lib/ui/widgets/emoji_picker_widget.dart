import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../providers/theme_provider.dart';

class EmojiPickerWidget extends StatefulWidget {
  final void Function(String emoji) onEmojiSelected;

  const EmojiPickerWidget({super.key, required this.onEmojiSelected});

  @override
  State<EmojiPickerWidget> createState() => _EmojiPickerWidgetState();
}

class _EmojiPickerWidgetState extends State<EmojiPickerWidget> {
  static const _recentKey = 'flutter_emoji_recent_history';
  static const _fallbackRecent = <String>[
    '😀',
    '😂',
    '🤣',
    '😊',
    '😍',
    '🥰',
    '😘',
    '😎',
    '🤩',
    '🥳',
    '🙂',
    '😉',
    '😅',
    '😇',
    '🤔',
    '😴',
    '😭',
    '😡',
    '👍',
    '👎',
    '👏',
    '🙏',
    '🙌',
    '❤️',
    '🔥',
    '✨',
    '💯',
    '🎉',
    '🤝',
    '💪',
    '🌈',
    '⭐',
  ];

  List<String> _recent = _fallbackRecent;

  static const _categories = <_EmojiCategory>[
    _EmojiCategory('Smileys', Icons.emoji_emotions_outlined, [
      '😀',
      '😃',
      '😄',
      '😁',
      '😅',
      '😂',
      '🤣',
      '😊',
      '😇',
      '🙂',
      '😉',
      '😌',
      '😍',
      '🥰',
      '😘',
      '😗',
      '😙',
      '😚',
      '😋',
      '😛',
      '😝',
      '😜',
      '🤪',
      '🤨',
      '🧐',
      '🤓',
      '😎',
      '🥸',
      '🤩',
      '🥳',
      '🤔',
      '🫡',
      '😴',
      '😭',
      '😡',
      '🤯',
      '🥺',
      '😮‍💨',
      '😶‍🌫️',
      '🤗',
      '🫠',
    ]),
    _EmojiCategory('Gestures', Icons.pan_tool_outlined, [
      '👍',
      '👎',
      '👊',
      '✊',
      '🤛',
      '🤜',
      '👏',
      '🙌',
      '👐',
      '🤲',
      '🤝',
      '🙏',
      '✌️',
      '🤟',
      '🤘',
      '👌',
      '✋',
      '🤚',
      '🫵',
      '💪',
      '👋',
      '🤏',
      '🫶',
      '👀',
      '💅',
      '🖐️',
      '☝️',
      '👇',
      '👈',
      '👉',
      '🤞',
      '🤙',
    ]),
    _EmojiCategory('Symbols', Icons.category_outlined, [
      '❤️',
      '🧡',
      '💛',
      '💚',
      '💙',
      '💜',
      '🖤',
      '🤍',
      '🤎',
      '💕',
      '💗',
      '💖',
      '💘',
      '💝',
      '⭐',
      '🌈',
      '☀️',
      '🌟',
      '🔥',
      '💯',
      '✨',
      '✅',
      '❌',
      '⚡',
      '🎉',
      '🎁',
      '🎈',
      '💡',
      '🔔',
      '🚀',
      '💬',
      '🔒',
    ]),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecent());
  }

  Future<void> _loadRecent() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getStringList(_recentKey);
      if (!mounted || stored == null || stored.isEmpty) return;
      setState(() => _recent = _mergeRecent(stored));
    } catch (error, stackTrace) {
      debugPrint('[EmojiPicker] Could not load recent emoji: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  List<String> _mergeRecent(Iterable<String> values) {
    return [
      ...values,
      ..._fallbackRecent,
    ].where((emoji) => emoji.isNotEmpty).fold(<String>[], (result, emoji) {
      if (!result.contains(emoji) && result.length < 32) result.add(emoji);
      return result;
    });
  }

  void _selectEmoji(String emoji) {
    final updated = _mergeRecent([emoji, ..._recent]);
    setState(() => _recent = updated);
    unawaited(_persistRecent(updated));
    widget.onEmojiSelected(emoji);
  }

  Future<void> _persistRecent(List<String> values) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(_recentKey, values);
    } catch (error, stackTrace) {
      debugPrint('[EmojiPicker] Could not save recent emoji: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<KeyboardThemeProvider>().currentTheme;
    final categories = <_EmojiCategory>[
      _EmojiCategory('Recent', Icons.history_rounded, _recent),
      ..._categories,
    ];

    return Container(
      height: 224,
      decoration: BoxDecoration(
        color: theme.keyboardBackground,
        border: Border(top: BorderSide(color: theme.keyBorder, width: 0.5)),
      ),
      child: DefaultTabController(
        length: categories.length,
        child: Column(
          children: [
            Container(
              height: 40,
              color: theme.suggestionBackground,
              child: TabBar(
                indicatorColor: theme.emojiCategoryActive,
                indicatorSize: TabBarIndicatorSize.label,
                labelColor: theme.emojiCategoryActive,
                unselectedLabelColor: theme.emojiCategoryInactive,
                tabs: categories
                    .map(
                      (category) => Tooltip(
                        message: category.name,
                        child: Tab(icon: Icon(category.icon, size: 19)),
                      ),
                    )
                    .toList(),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: categories
                    .map(
                      (category) => GridView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 8,
                              childAspectRatio: 1,
                            ),
                        itemCount: category.emojis.length,
                        itemBuilder: (context, index) {
                          final emoji = category.emojis[index];
                          return Semantics(
                            button: true,
                            label: 'Emoji $emoji',
                            child: InkResponse(
                              radius: 24,
                              onTap: () => _selectEmoji(emoji),
                              child: Center(
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 24),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmojiCategory {
  final String name;
  final IconData icon;
  final List<String> emojis;

  const _EmojiCategory(this.name, this.icon, this.emojis);
}
