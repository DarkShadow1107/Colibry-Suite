import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:fl_chart/fl_chart.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'extra_calculator_screens.dart';

class GraphScreen extends StatefulWidget {
  const GraphScreen({super.key});
  @override
  State<GraphScreen> createState() => _GraphScreenState();
}

class _GraphScreenState extends State<GraphScreen> {
  final _fn = TextEditingController(text: 'sin(x)');
  List<FlSpot> _spots = [];
  String _error = '';
  double _xMin = -10;
  double _xMax = 10;

  @override
  void dispose() {
    _fn.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _plot();
    });
  }

  void _plot() {
    try {
      final pts = <FlSpot>[];
      for (int i = 0; i <= 200; i++) {
        final x = _xMin + (i / 200) * (_xMax - _xMin);
        final y = _evalExpression(_fn.text, x);
        if (y.isFinite && y.abs() < 1000) pts.add(FlSpot(x, y));
      }
      setState(() {
        _spots = pts;
        _error = '';
      });
    } catch (e) {
      setState(() {
        _error = 'Parse error: $e';
        _spots = [];
      });
    }
  }

  double _evalExpression(String expr, double x) {
    return _GraphParser(expr.toLowerCase(), x).parse();
  }

  void _zoom(double factor) {
    if (!factor.isFinite || factor <= 0) return;

    final center = (_xMin + _xMax) / 2;
    final nextSpan = ((_xMax - _xMin).abs() * factor)
        .clamp(0.2, 2000.0)
        .toDouble();
    final nextMin = center - nextSpan / 2;
    final nextMax = center + nextSpan / 2;
    if (!center.isFinite || !nextMin.isFinite || !nextMax.isFinite) {
      return;
    }
    setState(() {
      _xMin = nextMin;
      _xMax = nextMax;
    });
    _plot();
  }

  void _resetZoom() {
    setState(() {
      _xMin = -10;
      _xMax = 10;
    });
    _plot();
  }

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'GRAPH',
      subtitle: 'PLOT FUNCTIONS',
      icon: LucideIcons.lineChart,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _fn,
              style: GlassTextStyles.bodyLarge.copyWith(
                color: GlassColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                hintText: 'f(x) = ...',
                hintStyle: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textMuted,
                ),
                filled: true,
                fillColor: GlassColors.glassWhite,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: GlassColors.glassBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.secondary),
                ),
              ),
              onSubmitted: (_) => _plot(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _plot,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    child: Text(
                      'PLOT',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: GlassColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _miniBtn('ZOOM-', () => _zoom(1.5), theme),
                const SizedBox(width: 6),
                _miniBtn('ZOOM+', () => _zoom(1 / 1.5), theme),
                const SizedBox(width: 6),
                _miniBtn('RESET', _resetZoom, theme),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'PLOT VIEWPORT',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.1,
                  ),
                ),
                const Spacer(),
                Text(
                  'X: ${_xMin.toStringAsFixed(1)} … ${_xMax.toStringAsFixed(1)}',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              height: 280,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            _error,
                            textAlign: TextAlign.center,
                            style: GlassTextStyles.bodySmall.copyWith(
                              color: GlassColors.accentPink,
                            ),
                          ),
                        ),
                      )
                    : RepaintBoundary(
                        child: SizedBox.expand(
                          child: LineChart(
                            LineChartData(
                              minX: _xMin,
                              maxX: _xMax,
                              minY: -10,
                              maxY: 10,
                              // ignore: prefer_const_constructors
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (_) => const FlLine(
                                  color: GlassColors.glassBorder,
                                  strokeWidth: 0.5,
                                ),
                              ),
                              titlesData: const FlTitlesData(show: false),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _spots,
                                  isCurved: true,
                                  color: theme.secondary,
                                  barWidth: 2.0,
                                  dotData: const FlDotData(show: false),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: theme.secondary.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Supported: sin, cos, tan, log, ln, sqrt, exp, pi, e, ^',
              style: GlassTextStyles.bodySmall,
            ),
          ],
        );
      },
    );
  }

  Widget _miniBtn(String label, VoidCallback onTap, ZenithThemeColors theme) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: Text(
          label,
          style: GlassTextStyles.labelSmall.copyWith(color: theme.secondary),
        ),
      ),
    );
  }
}

class _GraphParser {
  final String _source;
  final double _x;
  var _index = 0;

  _GraphParser(this._source, this._x);

  double parse() {
    _skipWhitespace();
    if (_index >= _source.length) throw const FormatException('Empty function');
    final value = _parseAdditive();
    _skipWhitespace();
    if (_index != _source.length) {
      throw FormatException('Unexpected character: ${_source[_index]}');
    }
    return value;
  }

  double _parseAdditive() {
    var value = _parseMultiplicative();
    while (true) {
      _skipWhitespace();
      if (_match('+')) {
        value += _parseMultiplicative();
      } else if (_match('-')) {
        value -= _parseMultiplicative();
      } else {
        return value;
      }
    }
  }

  double _parseMultiplicative() {
    var value = _parseUnary();
    while (true) {
      _skipWhitespace();
      if (_match('*')) {
        value *= _parseUnary();
      } else if (_match('/')) {
        value /= _parseUnary();
      } else if (_match('%')) {
        value %= _parseUnary();
      } else if (_startsPrimary()) {
        // Support useful graph shorthand such as 2x and 2sin(x).
        value *= _parseUnary();
      } else {
        return value;
      }
    }
  }

  double _parseUnary() {
    _skipWhitespace();
    if (_match('+')) return _parseUnary();
    if (_match('-')) return -_parseUnary();
    return _parsePower();
  }

  double _parsePower() {
    final base = _parsePrimary();
    _skipWhitespace();
    if (_match('^')) {
      return math.pow(base, _parseUnary()).toDouble();
    }
    return base;
  }

  double _parsePrimary() {
    _skipWhitespace();
    if (_index >= _source.length) throw const FormatException('Expected value');

    if (_match('(')) {
      final value = _parseAdditive();
      _expect(')', 'Missing )');
      return value;
    }

    final char = _source[_index];
    if (char == 'x') {
      _index++;
      return _x;
    }
    if (_isDigit(char) || char == '.') return _parseNumber();

    if (_isLetter(char)) {
      final name = _parseName();
      if (name == 'pi') return math.pi;
      if (name == 'e') return math.e;

      const functions = {'sin', 'cos', 'tan', 'log', 'ln', 'sqrt', 'exp'};
      if (!functions.contains(name)) {
        throw FormatException('Unknown function: $name');
      }
      _skipWhitespace();
      _expect('(', 'Expected ( after $name');
      final argument = _parseAdditive();
      _expect(')', 'Missing ) after $name');
      switch (name) {
        case 'sin':
          return math.sin(argument);
        case 'cos':
          return math.cos(argument);
        case 'tan':
          return math.tan(argument);
        case 'log':
          return argument <= 0 ? double.nan : math.log(argument) / math.ln10;
        case 'ln':
          return argument <= 0 ? double.nan : math.log(argument);
        case 'sqrt':
          return argument < 0 ? double.nan : math.sqrt(argument);
        case 'exp':
          return math.exp(argument);
      }
    }

    throw FormatException('Expected value at ${_source.substring(_index)}');
  }

  double _parseNumber() {
    final start = _index;
    var hasDigit = false;
    var hasDot = false;
    while (_index < _source.length) {
      final char = _source[_index];
      if (_isDigit(char)) {
        hasDigit = true;
        _index++;
      } else if (char == '.' && !hasDot) {
        hasDot = true;
        _index++;
      } else {
        break;
      }
    }
    if (!hasDigit) throw const FormatException('Invalid number');

    if (_index < _source.length && _source[_index] == 'e') {
      var exponentIndex = _index + 1;
      if (exponentIndex < _source.length &&
          (_source[exponentIndex] == '+' || _source[exponentIndex] == '-')) {
        exponentIndex++;
      }
      final exponentStart = exponentIndex;
      while (exponentIndex < _source.length &&
          _isDigit(_source[exponentIndex])) {
        exponentIndex++;
      }
      if (exponentIndex > exponentStart) _index = exponentIndex;
    }

    final value = double.tryParse(_source.substring(start, _index));
    if (value == null) throw const FormatException('Invalid number');
    return value;
  }

  String _parseName() {
    final start = _index;
    while (_index < _source.length && _isLetter(_source[_index])) {
      _index++;
    }
    return _source.substring(start, _index);
  }

  bool _startsPrimary() {
    if (_index >= _source.length) return false;
    final char = _source[_index];
    return char == '(' ||
        char == 'x' ||
        char == '.' ||
        _isDigit(char) ||
        _isLetter(char);
  }

  bool _match(String value) {
    if (_index < _source.length && _source[_index] == value) {
      _index++;
      return true;
    }
    return false;
  }

  void _expect(String value, String message) {
    if (!_match(value)) throw FormatException(message);
  }

  void _skipWhitespace() {
    while (_index < _source.length && _source[_index].trim().isEmpty) {
      _index++;
    }
  }

  bool _isDigit(String char) {
    final code = char.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }

  bool _isLetter(String char) {
    final code = char.codeUnitAt(0);
    return (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
  }
}

// ============================================
// STATISTICS
// ============================================
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});
  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final _input = TextEditingController(text: '1, 2, 3, 4, 5, 6, 7, 8, 9, 10');
  String _output = '';

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _compute() {
    try {
      final raw = _input.text
          .split(RegExp(r'[\s,;]+'))
          .where((s) => s.isNotEmpty)
          .toList();
      final values = raw.map((s) => double.parse(s)).toList()..sort();
      final n = values.length;
      if (n == 0) throw Exception('No data');
      if (values.any((value) => !value.isFinite)) {
        throw Exception('Values must be finite');
      }
      final mean = values.reduce((a, b) => a + b) / n;
      final median = n.isOdd
          ? values[n ~/ 2]
          : (values[n ~/ 2 - 1] + values[n ~/ 2]) / 2;
      final variance =
          values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
          n;
      final stddev = math.sqrt(variance);
      final mode = _calcMode(values);
      final min = values.first;
      final max = values.last;
      final q1 = _percentile(values, 0.25);
      final q3 = _percentile(values, 0.75);
      final modeText = _modeCount(values) > 1
          ? mode.toStringAsFixed(4)
          : 'No mode';
      setState(() {
        _output =
            'n = $n\n'
            'Mean = ${mean.toStringAsFixed(4)}\n'
            'Median = ${median.toStringAsFixed(4)}\n'
            'Mode = $modeText\n'
            'Std Dev (pop) = ${stddev.toStringAsFixed(4)}\n'
            'Variance = ${variance.toStringAsFixed(4)}\n'
            'Min = $min\nMax = $max\nRange = ${max - min}\n'
            'Q1 = ${q1.toStringAsFixed(4)}\nQ3 = ${q3.toStringAsFixed(4)}\nIQR = ${(q3 - q1).toStringAsFixed(4)}';
      });
    } catch (e) {
      setState(() {
        _output = 'Error: $e';
      });
    }
  }

  double _percentile(List<double> sorted, double p) {
    final idx = (sorted.length - 1) * p;
    final lo = idx.floor();
    final hi = idx.ceil();
    if (lo == hi) return sorted[lo];
    return sorted[lo] + (sorted[hi] - sorted[lo]) * (idx - lo);
  }

  double _calcMode(List<double> values) {
    final m = <double, int>{};
    for (final v in values) {
      m[v] = (m[v] ?? 0) + 1;
    }
    var best = values.first;
    var bestC = 0;
    m.forEach((k, v) {
      if (v > bestC) {
        bestC = v;
        best = k;
      }
    });
    return best;
  }

  int _modeCount(List<double> values) {
    final counts = <double, int>{};
    for (final value in values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
    return counts.values.fold(0, (best, count) => count > best ? count : best);
  }

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'STATISTICS',
      subtitle: 'DESCRIPTIVE',
      icon: LucideIcons.barChart2,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _input,
              maxLines: 3,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                hintText: '1, 2, 3, ...',
                filled: true,
                fillColor: GlassColors.glassWhite,
                contentPadding: const EdgeInsets.all(12),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: GlassColors.glassBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: theme.secondary),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _compute,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(
                'COMPUTE',
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Text(
                _output.isEmpty ? 'Enter data and tap COMPUTE' : _output,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  height: 1.6,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ============================================
// MATRIX
// ============================================
class MatrixScreen extends StatefulWidget {
  const MatrixScreen({super.key});
  @override
  State<MatrixScreen> createState() => _MatrixScreenState();
}

class _MatrixScreenState extends State<MatrixScreen> {
  int _size = 2;
  List<List<TextEditingController>> _a = [];
  List<List<TextEditingController>> _b = [];
  String _result = '';

  @override
  void initState() {
    super.initState();
    _resize(2);
  }

  void _resize(int n) {
    _disposeMatrix(_a);
    _disposeMatrix(_b);
    _a = List.generate(
      n,
      (_) => List.generate(n, (_) => TextEditingController(text: '0')),
    );
    _b = List.generate(
      n,
      (_) => List.generate(n, (_) => TextEditingController(text: '0')),
    );
  }

  void _disposeMatrix(List<List<TextEditingController>> matrix) {
    for (final row in matrix) {
      for (final controller in row) {
        controller.dispose();
      }
    }
  }

  @override
  void dispose() {
    _disposeMatrix(_a);
    _disposeMatrix(_b);
    super.dispose();
  }

  List<List<double>> _read(List<List<TextEditingController>> m) {
    return m.map((row) {
      return row.map((controller) {
        final value = double.tryParse(controller.text.trim());
        if (value == null || !value.isFinite) {
          throw const FormatException('Enter valid matrix values');
        }
        return value;
      }).toList();
    }).toList();
  }

  void _add() {
    _op((x, y) => _matAdd(x, y), 'A + B');
  }

  void _sub() {
    _op((x, y) => _matSub(x, y), 'A - B');
  }

  void _mul() {
    _op((x, y) => _matMul(x, y), 'A × B');
  }

  void _doDet() {
    _detOp();
  }

  void _inv() {
    _invOp();
  }

  void _op(
    List<List<double>> Function(List<List<double>>, List<List<double>>) fn,
    String label,
  ) {
    try {
      final r = fn(_read(_a), _read(_b));
      setState(() {
        _result = '$label:\n${_format(r)}';
      });
    } catch (e) {
      setState(() {
        _result = 'Error: $e';
      });
    }
  }

  void _detOp() {
    try {
      final d = _det(_read(_a));
      setState(() {
        _result = 'det(A) = ${d.toStringAsFixed(6)}';
      });
    } catch (e) {
      setState(() {
        _result = 'Error: $e';
      });
    }
  }

  void _invOp() {
    try {
      final inv = _inverse(_read(_a));
      setState(() {
        _result = 'A⁻¹:\n${_format(inv)}';
      });
    } catch (e) {
      setState(() {
        _result = 'Error: $e';
      });
    }
  }

  String _format(List<List<double>> m) {
    return m
        .map((r) => r.map((v) => v.toStringAsFixed(4).padLeft(10)).join(' '))
        .join('\n');
  }

  List<List<double>> _matAdd(List<List<double>> a, List<List<double>> b) {
    return List.generate(
      a.length,
      (i) => List.generate(a[0].length, (j) => a[i][j] + b[i][j]),
    );
  }

  List<List<double>> _matSub(List<List<double>> a, List<List<double>> b) {
    return List.generate(
      a.length,
      (i) => List.generate(a[0].length, (j) => a[i][j] - b[i][j]),
    );
  }

  List<List<double>> _matMul(List<List<double>> a, List<List<double>> b) {
    final n = a.length, p = b[0].length, k = b.length;
    final r = List.generate(n, (_) => List.filled(p, 0.0));
    for (int i = 0; i < n; i++) {
      for (int j = 0; j < p; j++) {
        for (int x = 0; x < k; x++) {
          r[i][j] += a[i][x] * b[x][j];
        }
      }
    }
    return r;
  }

  double _det(List<List<double>> m) {
    final n = m.length;
    if (n == 1) return m[0][0];
    if (n == 2) return m[0][0] * m[1][1] - m[0][1] * m[1][0];
    double d = 0;
    for (int c = 0; c < n; c++) {
      final sub = List.generate(
        n - 1,
        (i) => List.generate(n - 1, (j) => m[i + 1][j < c ? j : j + 1]),
      );
      d += (c.isEven ? 1 : -1) * m[0][c] * _det(sub);
    }
    return d;
  }

  List<List<double>> _inverse(List<List<double>> m) {
    final n = m.length;
    final aug = List.generate(
      n,
      (i) => [...m[i], ...List.generate(n, (j) => i == j ? 1.0 : 0.0)],
    );
    for (int p = 0; p < n; p++) {
      var pivotRow = p;
      for (var row = p + 1; row < n; row++) {
        if (aug[row][p].abs() > aug[pivotRow][p].abs()) {
          pivotRow = row;
        }
      }
      if (aug[pivotRow][p].abs() < 1e-12) {
        throw Exception('Singular matrix');
      }
      if (pivotRow != p) {
        final row = aug[p];
        aug[p] = aug[pivotRow];
        aug[pivotRow] = row;
      }
      final piv = aug[p][p];
      for (int j = 0; j < 2 * n; j++) {
        aug[p][j] /= piv;
      }
      for (int i = 0; i < n; i++) {
        if (i == p) continue;
        final f = aug[i][p];
        for (int j = 0; j < 2 * n; j++) {
          aug[i][j] -= f * aug[p][j];
        }
      }
    }
    return List.generate(n, (i) => aug[i].sublist(n, 2 * n));
  }

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'MATRIX',
      subtitle: '2x2 / 3x3',
      icon: LucideIcons.layoutGrid,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Size:', style: GlassTextStyles.bodySmall),
                const SizedBox(width: 8),
                ...[2, 3].map(
                  (n) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() {
                        _size = n;
                        _resize(n);
                        _result = '';
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _size == n
                              ? theme.secondary.withValues(alpha: 0.18)
                              : GlassColors.glassWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _size == n
                                ? theme.secondary
                                : GlassColors.glassBorder,
                          ),
                        ),
                        child: Text(
                          '${n}x$n',
                          style: GlassTextStyles.labelSmall.copyWith(
                            color: _size == n
                                ? theme.secondary
                                : GlassColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _matrixEditor('A', _a, theme)),
                const SizedBox(width: 8),
                Expanded(child: _matrixEditor('B', _b, theme)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _opBtn('A + B', _add, theme),
                _opBtn('A - B', _sub, theme),
                _opBtn('A × B', _mul, theme),
                _opBtn('det(A)', _doDet, theme),
                _opBtn('A⁻¹', _inv, theme),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Text(
                _result.isEmpty ? 'Choose an operation' : _result,
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  height: 1.5,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _matrixEditor(
    String label,
    List<List<TextEditingController>> m,
    ZenithThemeColors theme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: GlassTextStyles.labelSmall.copyWith(color: theme.secondary),
        ),
        const SizedBox(height: 4),
        Column(
          children: m
              .map(
                (row) => Row(
                  children: row
                      .map(
                        (c) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: TextField(
                              controller: c,
                              textAlign: TextAlign.center,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                              style: GlassTextStyles.bodySmall.copyWith(
                                color: GlassColors.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: true,
                                fillColor: GlassColors.glassWhite,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: const BorderSide(
                                    color: GlassColors.glassBorder,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide(
                                    color: theme.secondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _opBtn(String label, VoidCallback onTap, ZenithThemeColors theme) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.primary.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: GlassTextStyles.labelSmall.copyWith(color: theme.secondary),
        ),
      ),
    );
  }
}

// ============================================
// COMPLEX NUMBERS
// ============================================
class ComplexScreen extends StatefulWidget {
  const ComplexScreen({super.key});
  @override
  State<ComplexScreen> createState() => _ComplexScreenState();
}

class _ComplexScreenState extends State<ComplexScreen> {
  final _aR = TextEditingController(text: '3');
  final _aI = TextEditingController(text: '2');
  final _bR = TextEditingController(text: '1');
  final _bI = TextEditingController(text: '-4');
  String _op = '+';
  String _result = '';

  @override
  void dispose() {
    _aR.dispose();
    _aI.dispose();
    _bR.dispose();
    _bI.dispose();
    super.dispose();
  }

  void _compute() {
    try {
      final ar = double.tryParse(_aR.text) ?? 0;
      final ai = double.tryParse(_aI.text) ?? 0;
      final br = double.tryParse(_bR.text) ?? 0;
      final bi = double.tryParse(_bI.text) ?? 0;
      double r, i;
      switch (_op) {
        case '+':
          r = ar + br;
          i = ai + bi;
          break;
        case '-':
          r = ar - br;
          i = ai - bi;
          break;
        case '×':
          r = ar * br - ai * bi;
          i = ar * bi + ai * br;
          break;
        case '÷':
          final d = br * br + bi * bi;
          if (d == 0) throw Exception('Div by zero');
          r = (ar * br + ai * bi) / d;
          i = (ai * br - ar * bi) / d;
          break;
        default:
          r = ar;
          i = ai;
      }
      final mag = math.sqrt(r * r + i * i);
      final ang = math.atan2(i, r) * 180 / math.pi;
      setState(() {
        _result =
            'Rectangular: ${r.toStringAsFixed(4)} ${i >= 0 ? '+' : '-'} ${i.abs().toStringAsFixed(4)}i\n'
            'Magnitude: ${mag.toStringAsFixed(6)}\n'
            'Angle: ${ang.toStringAsFixed(4)}° (${(ang * math.pi / 180).toStringAsFixed(6)} rad)';
      });
    } catch (e) {
      setState(() {
        _result = 'Error: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'COMPLEX',
      subtitle: 'A + Bi',
      icon: LucideIcons.compass,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _numField('a (real)', _aR, theme),
                const SizedBox(width: 8),
                _numField('a (imag)', _aI, theme),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _numField('b (real)', _bR, theme),
                const SizedBox(width: 8),
                _numField('b (imag)', _bI, theme),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ['+', '-', '×', '÷'].map((o) {
                final sel = _op == o;
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _op = o),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: sel
                          ? theme.secondary.withValues(alpha: 0.18)
                          : GlassColors.glassWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: sel ? theme.secondary : GlassColors.glassBorder,
                      ),
                    ),
                    child: Text(
                      o,
                      style: GlassTextStyles.bodyLarge.copyWith(
                        color: sel ? theme.secondary : GlassColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _compute,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(
                'COMPUTE',
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Text(
                _result.isEmpty ? 'Enter values' : _result,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  height: 1.6,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _numField(
    String label,
    TextEditingController ctl,
    ZenithThemeColors theme,
  ) {
    return Expanded(
      child: TextField(
        controller: ctl,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        style: GlassTextStyles.bodyMedium.copyWith(
          color: GlassColors.textPrimary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GlassTextStyles.bodySmall.copyWith(
            color: GlassColors.textMuted,
          ),
          isDense: true,
          filled: true,
          fillColor: GlassColors.glassWhite,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: GlassColors.glassBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: theme.secondary),
          ),
        ),
      ),
    );
  }
}
