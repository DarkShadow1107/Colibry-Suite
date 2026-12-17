import 'package:flutter/material.dart';

class KeyboardThemeData {
  final String id;
  final String name;
  final Color keyBackground;
  final Color keyText;
  final Color keyBackgroundPressed;
  final Color keyPopupBackground;
  final Color keyPopupText;
  final Color keyBorder;
  final Color keyboardBackground;
  final Color suggestionText;
  final Color suggestionBackground;
  final Color accentColor;
  final Color functionKeyBackground;
  final Color functionKeyText;
  final Color clipboardItemBackground;
  final Color clipboardItemText;
  final Color emojiCategoryActive;
  final Color emojiCategoryInactive;
  final Color? gradientStart;
  final Color? gradientEnd;
  final Color? gradientHighlight;
  final Color? gradientHighlightSecondary;
  final double gradientAngle;
  final String? backgroundImage;

  const KeyboardThemeData({
    required this.id,
    required this.name,
    required this.keyBackground,
    required this.keyText,
    required this.keyBackgroundPressed,
    required this.keyPopupBackground,
    required this.keyPopupText,
    required this.keyBorder,
    required this.keyboardBackground,
    required this.suggestionText,
    required this.suggestionBackground,
    required this.accentColor,
    required this.functionKeyBackground,
    required this.functionKeyText,
    required this.clipboardItemBackground,
    required this.clipboardItemText,
    required this.emojiCategoryActive,
    required this.emojiCategoryInactive,
    this.gradientStart,
    this.gradientEnd,
    this.gradientHighlight,
    this.gradientHighlightSecondary,
    this.gradientAngle = 135,
    this.backgroundImage,
  });

  Color get resolvedGradientStart => gradientStart ?? keyboardBackground;

  Color get resolvedGradientEnd =>
      gradientEnd ?? Color.lerp(keyboardBackground, accentColor, 0.5)!;

  Color get resolvedGradientHighlight =>
      gradientHighlight ?? Color.lerp(keyText, Colors.white, 0.35)!;

  Color get resolvedGradientHighlightSecondary =>
      gradientHighlightSecondary ?? accentColor;

  KeyboardThemeData copyWith({Color? accentColor, double? gradientAngle}) {
    return KeyboardThemeData(
      id: id,
      name: name,
      keyBackground: keyBackground,
      keyText: keyText,
      keyBackgroundPressed: keyBackgroundPressed,
      keyPopupBackground: keyPopupBackground,
      keyPopupText: keyPopupText,
      keyBorder: keyBorder,
      keyboardBackground: keyboardBackground,
      suggestionText: suggestionText,
      suggestionBackground: suggestionBackground,
      accentColor: accentColor ?? this.accentColor,
      functionKeyBackground: functionKeyBackground,
      functionKeyText: functionKeyText,
      clipboardItemBackground: clipboardItemBackground,
      clipboardItemText: clipboardItemText,
      emojiCategoryActive: emojiCategoryActive,
      emojiCategoryInactive: emojiCategoryInactive,
      gradientStart: gradientStart,
      gradientEnd: gradientEnd,
      gradientHighlight: gradientHighlight,
      gradientHighlightSecondary: gradientHighlightSecondary,
      gradientAngle: gradientAngle ?? this.gradientAngle,
      backgroundImage: backgroundImage,
    );
  }
}
