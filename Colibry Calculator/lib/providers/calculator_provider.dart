import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:math' as math;
import '../models/calculation_history.dart';
import '../models/unit_conversion.dart';
import '../services/settings_service.dart';
import '../services/currency_service.dart';

enum CalculatorMode {
  standard,
  scientific,
  converter,
  programmer,
  equation,
  graph,
  statistics,
  matrix,
  complex,
  base,
  dateCalc,
  loan,
  tip,
  bmi,
  age,
}

enum _TokenType {
  number,
  operator,
  function,
  constant,
  lparen,
  rparen,
  factorial,
}

class _Token {
  final _TokenType type;
  final String value;
  const _Token(this.type, this.value);
}

class CalculatorProvider extends ChangeNotifier {
  String _expression = '';
  String _result = '0';
  bool _justEvaluated = false;
  double? _lastValue;
  final List<CalcHistoryEntry> _history = [];
  CalculatorMode _mode = CalculatorMode.standard;
  double _memory = 0.0;
  bool _hasMemory = false;

  double _converterInput = 1.0;
  String _converterFromUnit = 'm';
  String _converterToUnit = 'ft';
  UnitCategory _converterCategory = UnitCategory.length;
  double _converterResult = 0.0;
  Map<String, double>? _currencyRates;
  String? _currencyBase;
  DateTime? _currencyCheckedAt;
  bool _currencyRefreshFailed = false;
  bool _currencyLoading = false;
  bool _disposed = false;

  String get expression => _expression;
  String get result => _result;
  bool get justEvaluated => _justEvaluated;
  List<CalcHistoryEntry> get history => List.unmodifiable(_history);
  CalculatorMode get mode => _mode;
  double get memory => _memory;
  bool get hasMemory => _hasMemory;
  double get converterInput => _converterInput;
  String get converterFromUnit => _converterFromUnit;
  String get converterToUnit => _converterToUnit;
  UnitCategory get converterCategory => _converterCategory;
  double get converterResult => _converterResult;
  Map<String, double>? get currencyRates => _currencyRates;
  String? get currencyBase => _currencyBase;
  bool get currencyLoading => _currencyLoading;
  DateTime? get currencyCheckedAt => _currencyCheckedAt;
  bool get currencyRefreshFailed => _currencyRefreshFailed;

  void setMode(CalculatorMode m) {
    if (_mode != m) {
      _mode = m;
      notifyListeners();
      _persistMode();
    }
  }

  void loadMode(CalculatorMode m) {
    if (_mode != m) {
      _mode = m;
      notifyListeners();
    }
  }

  void _persistMode() {
    unawaited(SettingsService().setMode(_mode.index));
  }

  void inputNumber(String digit) {
    if (!RegExp(r'^\d$').hasMatch(digit)) return;
    if (_justEvaluated) {
      _expression = digit;
      _result = '0';
      _justEvaluated = false;
    } else {
      if (_expressionEndsWithValue && !_endsWithNumberCharacter(_expression)) {
        _expression += '\u00D7';
      }
      _expression += digit;
    }
    notifyListeners();
  }

  void inputOperator(String op) {
    const operators = {'+', '-', '\u00D7', '\u00F7', '^'};
    if (!operators.contains(op)) return;

    if (_justEvaluated && _result != 'Error') {
      final previous = _lastValue;
      if (previous == null || !previous.isFinite) {
        _expression = op == '-' ? '-' : '';
        _result = '0';
        _justEvaluated = false;
        notifyListeners();
        return;
      }
      final expressionValue = double.tryParse(_result) == previous
          ? _result
          : previous.toString();
      _expression = expressionValue + op;
      _result = '0';
      _justEvaluated = false;
    } else if (_expression.isEmpty && op == '-') {
      _expression = '-';
    } else if (_expression.isNotEmpty) {
      final last = _expression[_expression.length - 1];
      if (last == '+' || last == '\u00D7' || last == '\u00F7' || last == '^') {
        if (op == '-') {
          // Keep a unary minus after an operator, e.g. 2^(-3).
          _expression += op;
        } else {
          _expression = _expression.substring(0, _expression.length - 1) + op;
        }
      } else if (last == '-') {
        if (op == '-') return;
        final prefix = _expression.substring(0, _expression.length - 1);
        if (prefix.isEmpty || prefix.endsWith('(')) return;
        final previous = prefix[prefix.length - 1];
        _expression = _operators.contains(previous)
            ? prefix.substring(0, prefix.length - 1) + op
            : prefix + op;
      } else if (last == '(' && op == '-') {
        _expression += op;
      } else if (last == '(') {
        return;
      } else {
        _expression += op;
      }
    }
    _justEvaluated = false;
    notifyListeners();
  }

  void inputDecimal() {
    if (_justEvaluated) {
      _expression = '0.';
      _result = '0';
      _justEvaluated = false;
      notifyListeners();
      return;
    }

    var index = _expression.length - 1;
    while (index >= 0 && _isNumberCharacter(_expression[index])) {
      index--;
    }
    final currentNumber = _expression.substring(index + 1);
    if (currentNumber.contains('.')) return;

    if (_expression.isEmpty || _expression.endsWith('(') || _endsWithOperator) {
      _expression += '0.';
    } else if (_expressionEndsWithValue &&
        !_endsWithNumberCharacter(_expression)) {
      _expression += '\u00D70.';
    } else {
      _expression += '.';
    }
    notifyListeners();
  }

  void inputFunction(String func) {
    const functions = {
      'sin',
      'cos',
      'tan',
      'asin',
      'acos',
      'atan',
      'log',
      'ln',
      'sqrt',
    };
    if (!functions.contains(func)) return;
    if (_justEvaluated) {
      _expression = '$func(';
      _result = '0';
      _justEvaluated = false;
      notifyListeners();
      return;
    }
    if (_expressionEndsWithValue) _expression += '\u00D7';
    _expression += '$func(';
    notifyListeners();
  }

  void inputConstant(String constant) {
    if (constant != '\u03C0' && constant != 'e') return;
    if (_justEvaluated) {
      _expression = constant;
      _result = '0';
      _justEvaluated = false;
    } else {
      if (_expressionEndsWithValue) _expression += '\u00D7';
      _expression += constant;
    }
    notifyListeners();
  }

  void inputParenthesis(String paren) {
    if (paren != '(' && paren != ')') return;

    if (paren == '(') {
      if (_justEvaluated) {
        _expression = '';
        _result = '0';
        _justEvaluated = false;
      }
      if (_expressionEndsWithValue) _expression += '\u00D7';
      _expression += paren;
    } else if (_canCloseParenthesis) {
      _expression += paren;
    }
    notifyListeners();
  }

  void inputFactorial() {
    if (_justEvaluated) {
      final previous = double.tryParse(_result);
      if (previous == null || !previous.isFinite) return;
      _expression = '$_result!';
      _result = '0';
      _justEvaluated = false;
    } else if (_expressionEndsWithValue && !_expression.endsWith('!')) {
      _expression += '!';
    } else {
      return;
    }
    notifyListeners();
  }

  void clear() {
    _expression = '';
    _result = '0';
    _justEvaluated = false;
    notifyListeners();
  }

  void backspace() {
    if (_justEvaluated) {
      clear();
      return;
    }
    if (_expression.isEmpty) return;

    final funcMatches = [
      'asin(',
      'acos(',
      'atan(',
      'sqrt(',
      'sin(',
      'cos(',
      'tan(',
      'log(',
      'ln(',
    ];
    for (final f in funcMatches) {
      if (_expression.endsWith(f)) {
        _expression = _expression.substring(0, _expression.length - f.length);
        notifyListeners();
        return;
      }
    }

    _expression = _expression.substring(0, _expression.length - 1);
    notifyListeners();
  }

  bool get _expressionEndsWithValue {
    if (_expression.isEmpty) return false;
    final last = _expression[_expression.length - 1];
    return _isNumberCharacter(last) ||
        last == ')' ||
        last == '!' ||
        last == '\u03C0' ||
        last == 'e';
  }

  bool get _endsWithOperator {
    if (_expression.isEmpty) return false;
    return _operators.contains(_expression[_expression.length - 1]);
  }

  static const _operators = {'+', '-', '\u00D7', '\u00F7', '^'};

  bool get _canCloseParenthesis {
    if (!_expressionEndsWithValue) return false;
    var open = 0;
    var close = 0;
    for (final char in _expression.split('')) {
      if (char == '(') open++;
      if (char == ')') close++;
    }
    return open > close;
  }

  bool _endsWithNumberCharacter(String value) {
    return value.isNotEmpty && _isNumberCharacter(value[value.length - 1]);
  }

  bool _isNumberCharacter(String char) {
    return RegExp(r'^[0-9.]$').hasMatch(char);
  }

  void percentage() {
    _evaluate(scale: .01);
  }

  void evaluate() => _evaluate();

  void _evaluate({double scale = 1}) {
    if (_expression.isEmpty) {
      _lastValue = null;
      return;
    }
    final source = _justEvaluated && scale != 1 ? _result : _expression;
    final evalExpr = source.replaceAll('\u00D7', '*').replaceAll('\u00F7', '/');

    try {
      final output =
          (_justEvaluated && scale != 1 && _lastValue != null
              ? _lastValue!
              : _evaluateExpression(evalExpr)) *
          scale;
      if (!output.isFinite) throw const FormatException('Invalid result');
      _lastValue = output;
      _result = _formatNumber(output);

      _history.insert(
        0,
        CalcHistoryEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          expression: scale == 1 ? source : '($source)%',
          result: _result,
          timestamp: DateTime.now(),
        ),
      );
      if (_history.length > 100) {
        _history.removeLast();
      }

      _justEvaluated = true;
      if (scale != 1) _expression = _result;
      _persistHistory();
    } catch (e) {
      _lastValue = null;
      _result = 'Error';
      _justEvaluated = false;
    }
    notifyListeners();
  }

  void _persistHistory() {
    final s = SettingsService();
    unawaited(s.saveHistory(_history.map((e) => e.toJson()).toList()));
  }

  void useHistoryResult(int index) {
    if (index >= 0 && index < _history.length) {
      _expression = _history[index].result;
      _result = '0';
      _justEvaluated = false;
      notifyListeners();
    }
  }

  void clearHistory() {
    _history.clear();
    _persistHistory();
    notifyListeners();
  }

  void memoryClear() {
    _memory = 0.0;
    _hasMemory = false;
    _persistMemory();
    notifyListeners();
  }

  void memoryRecall() {
    _expression = _formatNumber(_memory);
    _result = '0';
    _justEvaluated = false;
    notifyListeners();
  }

  void memoryAdd() {
    if (!_justEvaluated) evaluate();
    final value = _lastValue;
    if (value != null && value.isFinite && (_memory + value).isFinite) {
      _memory += value;
      _hasMemory = true;
    }
    _persistMemory();
    notifyListeners();
  }

  void memorySubtract() {
    if (!_justEvaluated) evaluate();
    final value = _lastValue;
    if (value != null && value.isFinite && (_memory - value).isFinite) {
      _memory -= value;
      _hasMemory = true;
    }
    _persistMemory();
    notifyListeners();
  }

  void _persistMemory() {
    unawaited(SettingsService().setMemory(_memory));
  }

  void setConverterInput(double value) {
    if (!value.isFinite) return;
    _converterInput = value;
    _performConversion();
  }

  void appendConverterDigit(String digit) {
    if (!RegExp(r'^[0-9.]$').hasMatch(digit)) return;
    final current = _formatNumber(_converterInput);
    if (digit == '.' && current.contains('.')) return;
    final next = current == '0' && digit != '.' ? digit : '$current$digit';
    final parsed = double.tryParse(next);
    if (parsed != null && parsed.isFinite) {
      _converterInput = parsed;
      _performConversion();
    }
  }

  void setConverterFromUnit(String unit) {
    _converterFromUnit = unit;
    _performConversion();
  }

  void setConverterToUnit(String unit) {
    _converterToUnit = unit;
    _performConversion();
  }

  void setConverterCategory(UnitCategory category) {
    _converterCategory = category;
    final units = UnitConversionData.units[category]!;
    _converterFromUnit = units.first.symbol;
    _converterToUnit = units.length > 1 ? units[1].symbol : units.first.symbol;
    if (category == UnitCategory.currency) {
      unawaited(_ensureCurrencyLoaded());
    }
    _performConversion();
  }

  Future<void> _ensureCurrencyLoaded({bool force = false}) async {
    if (_disposed || _currencyLoading) return;
    _currencyLoading = true;
    notifyListeners();
    try {
      final snapshot = await CurrencyService.fetchRates('EUR', force: force);
      if (_disposed) return;
      _currencyRates = snapshot.rates;
      _currencyBase = 'EUR';
      _currencyCheckedAt = snapshot.checkedAt;
      _currencyRefreshFailed = snapshot.refreshFailed;
    } catch (_) {
      _currencyRefreshFailed = true;
    } finally {
      _currencyLoading = false;
      if (!_disposed) _performConversion();
    }
  }

  Future<void> refreshCurrencyRates() async {
    await _ensureCurrencyLoaded(force: true);
  }

  void swapConverterUnits() {
    final temp = _converterFromUnit;
    _converterFromUnit = _converterToUnit;
    _converterToUnit = temp;
    _performConversion();
  }

  void _performConversion() {
    try {
      if (!_converterInput.isFinite) {
        _converterResult = 0;
        notifyListeners();
        return;
      }
      if (_converterCategory == UnitCategory.currency) {
        _converterResult = _convertCurrency(
          _converterInput,
          _converterFromUnit,
          _converterToUnit,
        );
      } else {
        _converterResult = UnitConversionData.convert(
          _converterCategory,
          _converterInput,
          _converterFromUnit,
          _converterToUnit,
        );
      }
    } catch (_) {
      _converterResult = 0;
    }
    if (!_converterResult.isFinite) _converterResult = 0;
    notifyListeners();
  }

  double _convertCurrency(double amount, String from, String to) {
    final rates = _currencyRates;
    if (rates == null) {
      return UnitConversionData.convert(
        UnitCategory.currency,
        amount,
        from,
        to,
      );
    }
    final fromRate = rates[from] ?? _fallbackCurrencyRate(from);
    final toRate = rates[to] ?? _fallbackCurrencyRate(to);
    if (fromRate == 0) return amount;
    return amount * (toRate / fromRate);
  }

  double _fallbackCurrencyRate(String symbol) {
    final units = UnitConversionData.units[UnitCategory.currency]!;
    for (final unit in units) {
      if (unit.symbol == symbol) return unit.toBase;
    }
    return 1.0;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void loadHistory(List<Map<String, dynamic>> entries) {
    _history.clear();
    for (final e in entries) {
      if (_history.length >= 100) break;
      try {
        _history.add(CalcHistoryEntry.fromJson(e));
      } catch (_) {}
    }
    notifyListeners();
  }

  void loadMemory(double value) {
    _memory = value.isFinite ? value : 0.0;
    _hasMemory = _memory != 0.0;
    notifyListeners();
  }

  void loadHistoryList(List<CalcHistoryEntry> entries) {
    _history.clear();
    _history.addAll(entries.take(100));
    notifyListeners();
  }

  String _formatNumber(double n) {
    if (n.isNaN) return 'Error';
    if (n.isInfinite) return n > 0 ? '\u221E' : '-\u221E';
    if (n != 0 && (n.abs() < 1e-9 || n.abs() >= 1e15)) {
      return n.toString();
    }
    if (n == n.roundToDouble() && n.abs() < 1e15) {
      return n.toInt().toString();
    }
    final str = n.toStringAsFixed(12);
    final cleaned = str.replaceAll(RegExp(r'0+$'), '');
    if (cleaned.endsWith('.')) return cleaned.substring(0, cleaned.length - 1);
    return cleaned;
  }

  double _evaluateExpression(String expression) {
    return _ExpressionParser(_tokenizeExpression(expression)).parse();
  }

  List<_Token> _tokenizeExpression(String expression) {
    const functions = {
      'sin',
      'cos',
      'tan',
      'asin',
      'acos',
      'atan',
      'log',
      'ln',
      'sqrt',
    };
    final raw = <_Token>[];
    var index = 0;

    while (index < expression.length) {
      final char = expression[index];
      if (char.trim().isEmpty) {
        index++;
        continue;
      }

      if (_isAsciiDigit(char) || char == '.') {
        final start = index;
        var hasDigit = false;
        var hasDot = false;
        while (index < expression.length) {
          final current = expression[index];
          if (_isAsciiDigit(current)) {
            hasDigit = true;
            index++;
          } else if (current == '.' && !hasDot) {
            hasDot = true;
            index++;
          } else {
            break;
          }
        }

        if (!hasDigit) throw const FormatException('Invalid number');

        // Accept typed scientific notation without confusing the e constant:
        // 1e-3 is a number, while 2e remains 2 × e.
        if (index < expression.length && expression[index] == 'e') {
          var exponentIndex = index + 1;
          if (exponentIndex < expression.length &&
              (expression[exponentIndex] == '+' ||
                  expression[exponentIndex] == '-')) {
            exponentIndex++;
          }
          final exponentStart = exponentIndex;
          while (exponentIndex < expression.length &&
              _isAsciiDigit(expression[exponentIndex])) {
            exponentIndex++;
          }
          if (exponentIndex > exponentStart) index = exponentIndex;
        }

        raw.add(_Token(_TokenType.number, expression.substring(start, index)));
        continue;
      }

      if (_isAsciiLetter(char)) {
        final start = index;
        while (index < expression.length && _isAsciiLetter(expression[index])) {
          index++;
        }
        final name = expression.substring(start, index);
        if (name == 'e') {
          raw.add(const _Token(_TokenType.constant, 'e'));
        } else if (functions.contains(name)) {
          raw.add(_Token(_TokenType.function, name));
        } else {
          throw FormatException('Unknown function or constant: $name');
        }
        continue;
      }

      switch (char) {
        case '\u03C0':
          raw.add(const _Token(_TokenType.constant, '\u03C0'));
          index++;
          break;
        case '+':
        case '-':
        case '*':
        case '/':
        case '^':
          raw.add(_Token(_TokenType.operator, char));
          index++;
          break;
        case '(':
          raw.add(const _Token(_TokenType.lparen, '('));
          index++;
          break;
        case ')':
          raw.add(const _Token(_TokenType.rparen, ')'));
          index++;
          break;
        case '!':
          raw.add(const _Token(_TokenType.factorial, '!'));
          index++;
          break;
        default:
          throw FormatException('Unexpected character: $char');
      }
    }

    final tokens = <_Token>[];
    for (final token in raw) {
      if (tokens.isNotEmpty &&
          _needsImplicitMultiplication(tokens.last, token)) {
        tokens.add(const _Token(_TokenType.operator, '*'));
      }
      tokens.add(token);
    }
    return tokens;
  }

  bool _needsImplicitMultiplication(_Token left, _Token right) {
    final leftCanEndValue =
        left.type == _TokenType.number ||
        left.type == _TokenType.constant ||
        left.type == _TokenType.rparen ||
        left.type == _TokenType.factorial;
    final rightCanStartValue =
        right.type == _TokenType.number ||
        right.type == _TokenType.constant ||
        right.type == _TokenType.function ||
        right.type == _TokenType.lparen;
    return leftCanEndValue && rightCanStartValue;
  }

  bool _isAsciiDigit(String char) {
    return char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57;
  }

  bool _isAsciiLetter(String char) {
    final code = char.codeUnitAt(0);
    return (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
  }
}

class _ExpressionParser {
  final List<_Token> _tokens;
  var _index = 0;

  _ExpressionParser(this._tokens);

  double parse() {
    if (_tokens.isEmpty) throw const FormatException('Empty expression');
    final value = _parseAdditive();
    if (_index != _tokens.length) {
      throw const FormatException('Unexpected token');
    }
    return value;
  }

  double _parseAdditive() {
    var value = _parseMultiplicative();
    while (_matchOperator('+') || _matchOperator('-')) {
      final operator = _previous().value;
      final right = _parseMultiplicative();
      value = operator == '+' ? value + right : value - right;
    }
    return value;
  }

  double _parseMultiplicative() {
    var value = _parseUnary();
    while (true) {
      if (_matchOperator('*') || _matchOperator('/')) {
        final operator = _previous().value;
        final right = _parseUnary();
        if (operator == '/') {
          if (right == 0) throw const FormatException('Division by zero');
          value /= right;
        } else {
          value *= right;
        }
      } else if (_startsPrimary(_peek)) {
        // The tokenizer normally inserts *, but keeping this here makes the
        // parser resilient if it is ever fed a token stream directly.
        value *= _parseUnary();
      } else {
        break;
      }
    }
    return value;
  }

  double _parseUnary() {
    if (_matchOperator('+')) return _parseUnary();
    if (_matchOperator('-')) return -_parseUnary();
    return _parsePower();
  }

  double _parsePower() {
    final base = _parsePostfix();
    if (_matchOperator('^')) {
      final exponent = _parseUnary();
      return math.pow(base, exponent).toDouble();
    }
    return base;
  }

  double _parsePostfix() {
    var value = _parsePrimary();
    while (_matchType(_TokenType.factorial)) {
      if (!value.isFinite || value < 0 || value != value.roundToDouble()) {
        throw const FormatException('Invalid factorial input');
      }
      final n = value.toInt();
      if (n > 170) {
        throw const FormatException('Factorial is limited to 170');
      }
      var factorial = 1.0;
      for (var i = 2; i <= n; i++) {
        factorial *= i;
      }
      value = factorial;
    }
    return value;
  }

  double _parsePrimary() {
    if (_matchType(_TokenType.number)) {
      final value = double.tryParse(_previous().value);
      if (value == null || !value.isFinite) {
        throw const FormatException('Invalid number');
      }
      return value;
    }

    if (_matchType(_TokenType.constant)) {
      return _previous().value == 'π' ? math.pi : math.e;
    }

    if (_matchType(_TokenType.function)) {
      final name = _previous().value;
      _expectType(_TokenType.lparen, 'Expected ( after $name');
      final argument = _parseAdditive();
      _expectType(_TokenType.rparen, 'Missing ) after $name');
      return _applyFunction(name, argument);
    }

    if (_matchType(_TokenType.lparen)) {
      final value = _parseAdditive();
      _expectType(_TokenType.rparen, 'Missing )');
      return value;
    }

    throw const FormatException('Expected a number');
  }

  double _applyFunction(String name, double value) {
    switch (name) {
      case 'sin':
        return math.sin(value);
      case 'cos':
        return math.cos(value);
      case 'tan':
        return math.tan(value);
      case 'asin':
        if (value < -1 || value > 1) {
          throw const FormatException('Invalid asin input');
        }
        return math.asin(value);
      case 'acos':
        if (value < -1 || value > 1) {
          throw const FormatException('Invalid acos input');
        }
        return math.acos(value);
      case 'atan':
        return math.atan(value);
      case 'log':
        if (value <= 0) throw const FormatException('Invalid log input');
        return math.log(value) / math.ln10;
      case 'ln':
        if (value <= 0) throw const FormatException('Invalid ln input');
        return math.log(value);
      case 'sqrt':
        if (value < 0) throw const FormatException('Invalid sqrt input');
        return math.sqrt(value);
      default:
        throw FormatException('Unknown function: $name');
    }
  }

  bool _startsPrimary(_Token? token) {
    if (token == null) return false;
    return token.type == _TokenType.number ||
        token.type == _TokenType.constant ||
        token.type == _TokenType.function ||
        token.type == _TokenType.lparen;
  }

  bool _matchOperator(String value) {
    if (_peek?.type == _TokenType.operator && _peek?.value == value) {
      _index++;
      return true;
    }
    return false;
  }

  bool _matchType(_TokenType type) {
    if (_peek?.type == type) {
      _index++;
      return true;
    }
    return false;
  }

  void _expectType(_TokenType type, String message) {
    if (!_matchType(type)) throw FormatException(message);
  }

  _Token _previous() => _tokens[_index - 1];

  _Token? get _peek => _index < _tokens.length ? _tokens[_index] : null;
}
