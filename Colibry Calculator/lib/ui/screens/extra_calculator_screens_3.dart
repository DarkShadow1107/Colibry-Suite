import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'extra_calculator_screens.dart';

// ============================================
// DATE CALCULATOR
// ============================================
class DateCalcScreen extends StatefulWidget {
  const DateCalcScreen({super.key});
  @override
  State<DateCalcScreen> createState() => _DateCalcScreenState();
}

class _DateCalcScreenState extends State<DateCalcScreen> {
  DateTime _d1 = DateTime.now();
  DateTime _d2 = DateTime.now().add(const Duration(days: 30));
  String _output = '';

  Future<void> _pickDate(BuildContext context, bool first) async {
    final firstDate = DateTime(1900, 1, 1);
    final lastDate = DateTime(2200, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: first ? _d1 : _d2,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) {
      setState(() {
        if (first) {
          _d1 = _dateOnly(picked);
        } else {
          _d2 = _dateOnly(picked);
        }
      });
    }
  }

  void _compute() {
    final first = _dateOnly(_d1);
    final second = _dateOnly(_d2);
    final diff = second.difference(first).inDays.abs();
    final weeks = diff ~/ 7;
    final days = diff % 7;
    final months =
        ((second.year - first.year) * 12 + (second.month - first.month)).abs();
    final years = (diff / 365.25).abs();
    setState(() {
      _output =
          'Days between: $diff\nWeeks: $weeks, days: $days\nMonths (approx): $months\nYears (approx): ${years.toStringAsFixed(2)}';
    });
  }

  Future<void> _addDays(int days) async {
    final firstDate = DateTime(1900, 1, 1);
    final lastDate = DateTime(2200, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: _d1,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) {
      final candidate = _dateOnly(picked.add(Duration(days: days)));
      if (candidate.isBefore(firstDate) || candidate.isAfter(lastDate)) {
        setState(() => _output = 'Result is outside the supported date range');
        return;
      }
      setState(() {
        _d1 = _dateOnly(picked);
        _d2 = candidate;
        _output =
            '$days days from ${DateFormat('yyyy-MM-dd').format(_d1)} = ${DateFormat('yyyy-MM-dd').format(_d2)}';
      });
    }
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'DATE',
      subtitle: 'DAYS BETWEEN / ADD',
      icon: LucideIcons.calendar,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dateRow('First date', _d1, () => _pickDate(context, true), theme),
            const SizedBox(height: 8),
            _dateRow(
              'Second date',
              _d2,
              () => _pickDate(context, false),
              theme,
            ),
            const SizedBox(height: 12),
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
                'DIFFERENCE',
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _quickBtn('+7 days', () => _addDays(7)),
                _quickBtn('+30 days', () => _addDays(30)),
                _quickBtn('+90 days', () => _addDays(90)),
                _quickBtn('+1 year', () => _addDays(365)),
                _quickBtn('-7 days', () => _addDays(-7)),
                _quickBtn('-30 days', () => _addDays(-30)),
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
                _output.isEmpty ? 'Pick dates and tap DIFFERENCE' : _output,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  height: 1.6,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _dateRow(
    String label,
    DateTime d,
    VoidCallback onTap,
    ZenithThemeColors theme,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: Row(
          children: [
            Text(label, style: GlassTextStyles.bodySmall),
            const Spacer(),
            Text(
              DateFormat('yyyy-MM-dd').format(d),
              style: GlassTextStyles.bodyMedium.copyWith(
                color: theme.secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              LucideIcons.calendarDays,
              size: 16,
              color: GlassColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickBtn(String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: Text(label, style: GlassTextStyles.labelSmall),
      ),
    );
  }
}

// ============================================
// LOAN / MORTGAGE
// ============================================
class LoanScreen extends StatefulWidget {
  const LoanScreen({super.key});
  @override
  State<LoanScreen> createState() => _LoanScreenState();
}

class _LoanScreenState extends State<LoanScreen> {
  final _principal = TextEditingController(text: '200000');
  final _rate = TextEditingController(text: '5.5');
  final _years = TextEditingController(text: '30');
  String _output = '';

  @override
  void dispose() {
    _principal.dispose();
    _rate.dispose();
    _years.dispose();
    super.dispose();
  }

  void _compute() {
    final principal = double.tryParse(_principal.text.trim());
    final annualRate = double.tryParse(_rate.text.trim());
    final years = double.tryParse(_years.text.trim());
    if (principal == null ||
        annualRate == null ||
        years == null ||
        !principal.isFinite ||
        !annualRate.isFinite ||
        !years.isFinite ||
        principal <= 0 ||
        annualRate < 0 ||
        years <= 0) {
      setState(() {
        _output = 'Enter valid values';
      });
      return;
    }
    final p = principal;
    final r = annualRate / 100 / 12;
    final n = years * 12;
    double m;
    if (r == 0) {
      m = p / n;
    } else {
      m = p * (r * math.pow(1 + r, n)) / (math.pow(1 + r, n) - 1);
    }
    final total = m * n;
    final interest = total - p;
    if (!m.isFinite || !total.isFinite || !interest.isFinite) {
      setState(() {
        _output = 'Values are too large';
      });
      return;
    }
    setState(() {
      _output =
          'Monthly payment: ${_money(m)}\n'
          'Total payment: ${_money(total)}\n'
          'Total interest: ${_money(interest)}\n'
          'Payments: ${n.toInt()}';
    });
  }

  String _money(double v) => v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'LOAN',
      subtitle: 'MORTGAGE / INSTALLMENT',
      icon: LucideIcons.banknote,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field('Principal', _principal, theme, suffix: '\$'),
            const SizedBox(height: 8),
            _field('Annual rate (%)', _rate, theme, suffix: '%'),
            const SizedBox(height: 8),
            _field('Years', _years, theme),
            const SizedBox(height: 12),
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
                'CALCULATE',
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
                _output.isEmpty ? 'Enter values' : _output,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  height: 1.7,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _field(
    String label,
    TextEditingController ctl,
    ZenithThemeColors theme, {
    String? suffix,
  }) {
    return TextField(
      controller: ctl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: GlassTextStyles.bodyMedium.copyWith(
        color: GlassColors.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GlassTextStyles.bodySmall,
        suffixText: suffix,
        filled: true,
        fillColor: GlassColors.glassWhite,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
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
    );
  }
}

// ============================================
// TIP CALCULATOR
// ============================================
class TipScreen extends StatefulWidget {
  const TipScreen({super.key});
  @override
  State<TipScreen> createState() => _TipScreenState();
}

class _TipScreenState extends State<TipScreen> {
  final _bill = TextEditingController(text: '50.00');
  double _percent = 15;
  int _people = 1;
  String _output = '';

  @override
  void dispose() {
    _bill.dispose();
    super.dispose();
  }

  void _compute() {
    final b = double.tryParse(_bill.text.trim());
    if (b == null || !b.isFinite || b < 0) {
      setState(() {
        _output = 'Enter a valid bill amount';
      });
      return;
    }
    final tip = b * _percent / 100;
    final total = b + tip;
    final per = total / math.max(1, _people);
    setState(() {
      _output =
          'Tip: \$${tip.toStringAsFixed(2)}\nTotal: \$${total.toStringAsFixed(2)}\nPer person: \$${per.toStringAsFixed(2)}';
    });
  }

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'TIP',
      subtitle: 'BILL SPLIT',
      icon: LucideIcons.receipt,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _bill,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: GlassTextStyles.bodyLarge.copyWith(
                color: GlassColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                labelText: 'Bill amount',
                labelStyle: GlassTextStyles.bodySmall,
                prefixText: '\$ ',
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
            const SizedBox(height: 16),
            Text(
              'Tip: ${_percent.toStringAsFixed(0)}%',
              style: GlassTextStyles.bodySmall,
            ),
            Slider(
              value: _percent,
              min: 0,
              max: 30,
              divisions: 30,
              activeColor: theme.secondary,
              label: '${_percent.toStringAsFixed(0)}%',
              onChanged: (v) => setState(() => _percent = v),
            ),
            const SizedBox(height: 8),
            Text('People: $_people', style: GlassTextStyles.bodySmall),
            Slider(
              value: _people.toDouble(),
              min: 1,
              max: 20,
              divisions: 19,
              activeColor: theme.secondary,
              label: '$_people',
              onChanged: (v) => setState(() => _people = v.round()),
            ),
            const SizedBox(height: 12),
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
                'CALCULATE',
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
                _output.isEmpty ? 'Adjust and calculate' : _output,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  height: 1.6,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
// BMI
// ============================================
class BmiScreen extends StatefulWidget {
  const BmiScreen({super.key});
  @override
  State<BmiScreen> createState() => _BmiScreenState();
}

class _BmiScreenState extends State<BmiScreen> {
  final _weight = TextEditingController(text: '70');
  final _height = TextEditingController(text: '175');
  String _unit = 'metric';
  String _output = '';

  @override
  void dispose() {
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  void _compute() {
    final enteredWeight = double.tryParse(_weight.text.trim());
    var h = double.tryParse(_height.text.trim());
    if (enteredWeight == null ||
        h == null ||
        !enteredWeight.isFinite ||
        !h.isFinite ||
        enteredWeight <= 0 ||
        h <= 0) {
      setState(() {
        _output = 'Enter valid measurements';
      });
      return;
    }
    var w = enteredWeight;
    if (_unit == 'imperial') {
      w *= 0.45359237;
      h *= 0.0254;
    } else {
      h /= 100;
    }
    if (w <= 0 || h <= 0) {
      setState(() {
        _output = 'Invalid';
      });
      return;
    }
    final bmi = w / (h * h);
    String cat;
    if (bmi < 18.5) {
      cat = 'Underweight';
    } else if (bmi < 25) {
      cat = 'Normal';
    } else if (bmi < 30) {
      cat = 'Overweight';
    } else {
      cat = 'Obese';
    }
    setState(() {
      _output =
          'BMI: ${bmi.toStringAsFixed(1)}\nCategory: $cat\n\n'
          'Underweight: <18.5\nNormal: 18.5 - 24.9\nOverweight: 25 - 29.9\nObese: ≥30';
    });
  }

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'BMI',
      subtitle: 'BODY MASS INDEX',
      icon: LucideIcons.heartPulse,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _unitBtn('Metric (kg, cm)', 'metric', theme),
                const SizedBox(width: 6),
                _unitBtn('Imperial (lb, in)', 'imperial', theme),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: GlassTextStyles.bodyLarge.copyWith(
                color: GlassColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                labelText: _unit == 'metric' ? 'Weight (kg)' : 'Weight (lb)',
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
            TextField(
              controller: _height,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: GlassTextStyles.bodyLarge.copyWith(
                color: GlassColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                labelText: _unit == 'metric' ? 'Height (cm)' : 'Height (in)',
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
            const SizedBox(height: 12),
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
                'CALCULATE',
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
                _output.isEmpty ? 'Enter values' : _output,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  height: 1.7,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _unitBtn(String label, String u, ZenithThemeColors theme) {
    final sel = _unit == u;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _unit = u),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: sel
                ? theme.secondary.withValues(alpha: 0.18)
                : GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: sel ? theme.secondary : GlassColors.glassBorder,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GlassTextStyles.labelSmall.copyWith(
              color: sel ? theme.secondary : GlassColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================
// AGE
// ============================================
class AgeScreen extends StatefulWidget {
  const AgeScreen({super.key});
  @override
  State<AgeScreen> createState() => _AgeScreenState();
}

class _AgeScreenState extends State<AgeScreen> {
  DateTime _dob = DateTime(2000, 1, 1);
  String _output = '';

  Future<void> _pick() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _dob = DateTime(picked.year, picked.month, picked.day));
    }
  }

  void _compute() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_dob.isAfter(today)) {
      setState(() => _output = 'Date of birth cannot be in the future');
      return;
    }
    int years = now.year - _dob.year;
    int months = today.month - _dob.month;
    int days = today.day - _dob.day;
    if (days < 0) {
      months--;
      final prevMonth = now.month == 1 ? 12 : now.month - 1;
      final prevYear = now.month == 1 ? now.year - 1 : now.year;
      days += DateTime(prevYear, prevMonth + 1, 0).day;
    }
    if (months < 0) {
      years--;
      months += 12;
    }
    final totalDays = today.difference(_dob).inDays;
    final totalWeeks = totalDays ~/ 7;
    final totalHours = totalDays * 24;
    final nextBday = _nextBirthday();
    setState(() {
      _output =
          'Age: $years years, $months months, $days days\n'
          'Total days: $totalDays\n'
          'Total weeks: $totalWeeks\n'
          'Total hours: $totalHours\n'
          'Next birthday in: ${nextBday.inDays} days';
    });
  }

  Duration _nextBirthday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime birthdayForYear(int year) {
      final isLeapYear = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
      final day = _dob.month == 2 && _dob.day == 29 && !isLeapYear
          ? 28
          : _dob.day;
      return DateTime(year, _dob.month, day);
    }

    var next = birthdayForYear(today.year);
    if (next.isBefore(today)) next = birthdayForYear(today.year + 1);
    return next.difference(today);
  }

  @override
  Widget build(BuildContext context) {
    // theme not used at this level
    return BaseCalculatorScreen(
      title: 'AGE',
      subtitle: 'EXACT AGE',
      icon: LucideIcons.cake,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: _pick,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: GlassColors.glassBorder),
                ),
                child: Row(
                  children: [
                    Text('Date of birth', style: GlassTextStyles.bodySmall),
                    const Spacer(),
                    Text(
                      DateFormat('yyyy-MM-dd').format(_dob),
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: theme.secondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      LucideIcons.calendarDays,
                      size: 16,
                      color: GlassColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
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
                'CALCULATE',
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
                _output.isEmpty ? 'Pick date and tap CALCULATE' : _output,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                  height: 1.7,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
