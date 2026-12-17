import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_keyboard/services/text_editing.dart';

void main() {
  test('backspace removes whole emoji and combining sequences', () {
    for (final character in ['😀', '👨‍👩‍👧‍👦', 'e\u0301']) {
      final text = 'A${character}B';
      final next = deletePreviousCharacter(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: 1 + character.length),
        ),
      );
      expect(next.text, 'AB');
      expect(next.selection.baseOffset, 1);
    }
  });

  test('backspace deletes the selection before other content', () {
    const value = TextEditingValue(
      text: 'one two',
      selection: TextSelection(baseOffset: 4, extentOffset: 7),
    );
    final next = deletePreviousCharacter(value);
    expect(next.text, 'one ');
    expect(next.selection.baseOffset, 4);
  });
}
