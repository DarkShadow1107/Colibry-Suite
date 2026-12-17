import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_notes/utils/dictation_buffer.dart';

void main() {
  test('partial recognition replaces the preceding hypothesis', () {
    final buffer = DictationBuffer();
    var value = const TextEditingValue(
      text: 'Hello',
      selection: TextSelection.collapsed(offset: 5),
    );
    value = buffer.apply(value, 'wor');
    value = buffer.apply(value, 'world');
    expect(value.text, 'Hello world');
    expect(value.selection.baseOffset, value.text.length);
  });

  test('selected text is replaced and later user edits survive', () {
    final buffer = DictationBuffer();
    var value = const TextEditingValue(
      text: 'A old end',
      selection: TextSelection(baseOffset: 2, extentOffset: 5),
    );
    value = buffer.apply(value, 'new');
    expect(value.text, 'A new end');
    value = const TextEditingValue(
      text: 'A new end!',
      selection: TextSelection.collapsed(offset: 10),
    );
    value = buffer.apply(value, 'more');
    expect(value.text, 'A new end! more');
  });
}
