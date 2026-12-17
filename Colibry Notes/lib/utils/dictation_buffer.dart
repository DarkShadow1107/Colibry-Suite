import 'package:flutter/services.dart';

/// Replaces interim speech hypotheses instead of appending each hypothesis.
/// User edits between callbacks start a new insertion rather than being lost.
class DictationBuffer {
  String? _lastText;
  int _start = 0;
  int _end = 0;

  void reset() => _lastText = null;

  TextEditingValue apply(TextEditingValue value, String words) {
    if (_lastText != value.text ||
        !value.selection.isCollapsed ||
        value.selection.extentOffset != _end) {
      final selection = value.selection;
      _start = selection.isValid
          ? selection.start.clamp(0, value.text.length)
          : value.text.length;
      _end = selection.isValid
          ? selection.end.clamp(_start, value.text.length)
          : _start;
    }
    final prefix = value.text.substring(0, _start);
    final suffix = value.text.substring(_end);
    final separator =
        prefix.isNotEmpty &&
            !RegExp(r'\s$').hasMatch(prefix) &&
            words.isNotEmpty
        ? ' '
        : '';
    final insertion = '$separator$words';
    final result = '$prefix$insertion$suffix';
    _end = _start + insertion.length;
    _lastText = result;
    return TextEditingValue(
      text: result,
      selection: TextSelection.collapsed(offset: _end),
    );
  }
}
