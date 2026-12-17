import 'package:characters/characters.dart';
import 'package:flutter/services.dart';

/// Deletes a selection or one user-perceived character before the caret.
TextEditingValue deletePreviousCharacter(TextEditingValue value) {
  final selection = value.selection;
  final length = value.text.length;
  final start = selection.isValid ? selection.start.clamp(0, length) : length;
  final end = selection.isValid ? selection.end.clamp(start, length) : length;
  if (start != end) {
    return TextEditingValue(
      text: value.text.replaceRange(start, end, ''),
      selection: TextSelection.collapsed(offset: start),
    );
  }
  if (start == 0) return value;
  final before = value.text.substring(0, start);
  final removeLength = before.characters.last.length;
  final newStart = start - removeLength;
  return TextEditingValue(
    text: value.text.replaceRange(newStart, start, ''),
    selection: TextSelection.collapsed(offset: newStart),
  );
}
