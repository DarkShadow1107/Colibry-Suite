import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../providers/calculator_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import 'settings_sheet.dart';

class BaseCalculatorScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget Function(BuildContext, CalculatorProvider, ZenithThemeColors)
  body;

  const BaseCalculatorScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CalculatorProvider>();
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _Header(
                        icon: icon,
                        title: title,
                        subtitle: subtitle,
                        theme: theme,
                      ),
                      const Spacer(),
                      _SettingsButton(theme: theme),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GlassContainer(
                    padding: const EdgeInsets.all(16),
                    child: body(context, provider, theme),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final ZenithThemeColors theme;
  const _Header({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.theme,
  });
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.primary,
            gradient: theme.gradientPrimaryToSecondary(),
            boxShadow: [
              BoxShadow(
                color: theme.secondary.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(icon, color: GlassColors.textPrimary, size: 16),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GlassTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                fontSize: 16,
              ),
            ),
            Text(
              subtitle,
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsButton extends StatelessWidget {
  final ZenithThemeColors theme;
  const _SettingsButton({required this.theme});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        shape: BoxShape.circle,
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: IconButton(
        icon: const Icon(
          LucideIcons.settings,
          size: 16,
          color: GlassColors.textSecondary,
        ),
        onPressed: () => SettingsSheet.show(context),
        splashRadius: 18,
      ),
    );
  }
}

// ============================================
// PROGRAMMER MODE
// ============================================
class ProgrammerScreen extends StatefulWidget {
  const ProgrammerScreen({super.key});
  @override
  State<ProgrammerScreen> createState() => _ProgrammerScreenState();
}

class _ProgrammerScreenState extends State<ProgrammerScreen> {
  String _input = '0';
  String _base = 'DEC';

  void _addDigit(String d) {
    if (!RegExp(r'^[0-9A-F]$').hasMatch(d)) return;
    final baseMap = {'BIN': 2, 'OCT': 8, 'DEC': 10, 'HEX': 16};
    final radix = baseMap[_base]!;
    final value = int.tryParse(d, radix: 16);
    if (value == null || value >= radix) return;
    setState(() {
      if (_input == '0') {
        _input = d;
      } else {
        _input += d;
      }
    });
  }

  void _changeBase(String base) {
    if (base == _base) return;
    final radix = {'BIN': 2, 'OCT': 8, 'DEC': 10, 'HEX': 16}[_base]!;
    final value = int.tryParse(_input, radix: radix);
    setState(() {
      _base = base;
      _input = value == null
          ? '0'
          : value
                .toRadixString(
                  {'BIN': 2, 'OCT': 8, 'DEC': 10, 'HEX': 16}[base]!,
                )
                .toUpperCase();
    });
  }

  @override
  Widget build(BuildContext context) {
    return BaseCalculatorScreen(
      title: 'PROGRAMMER',
      subtitle: 'BIN / OCT / DEC / HEX',
      icon: LucideIcons.binary,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BaseSelector(current: _base, onChange: _changeBase, theme: theme),
            const SizedBox(height: 12),
            _ResultBox(input: _input, base: _base, theme: theme),
            const SizedBox(height: 12),
            _BitOpsRow(
              input: _input,
              base: _base,
              onChanged: (s) => setState(() => _input = s),
              theme: theme,
            ),
            const SizedBox(height: 12),
            _ProgrammerPad(
              onDigit: _addDigit,
              onClear: () => setState(() => _input = '0'),
              onBack: () => setState(() {
                if (_input.length > 1) {
                  _input = _input.substring(0, _input.length - 1);
                } else {
                  _input = '0';
                }
              }),
              theme: theme,
              base: _base,
            ),
          ],
        );
      },
    );
  }
}

class _BaseSelector extends StatelessWidget {
  final String current;
  final ValueChanged<String> onChange;
  final ZenithThemeColors theme;
  const _BaseSelector({
    required this.current,
    required this.onChange,
    required this.theme,
  });
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: ['HEX', 'DEC', 'OCT', 'BIN'].map((b) {
        final sel = current == b;
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onChange(b),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
              b,
              style: GlassTextStyles.labelSmall.copyWith(
                color: sel ? theme.secondary : GlassColors.textPrimary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _ResultBox extends StatelessWidget {
  final String input;
  final String base;
  final ZenithThemeColors theme;
  const _ResultBox({
    required this.input,
    required this.base,
    required this.theme,
  });
  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(input, radix: _r(base));
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(
            'HEX',
            n == null ? 'Error' : n.toRadixString(16).toUpperCase(),
            theme,
          ),
          _row('DEC', n == null ? 'Error' : n.toString(), theme),
          _row('OCT', n == null ? 'Error' : n.toRadixString(8), theme),
          _row('BIN', n == null ? 'Error' : n.toRadixString(2), theme),
        ],
      ),
    );
  }

  Widget _row(String label, String value, ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(
              label,
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _r(String b) => {'BIN': 2, 'OCT': 8, 'DEC': 10, 'HEX': 16}[b]!;
}

class _BitOpsRow extends StatelessWidget {
  final String input;
  final String base;
  final ValueChanged<String> onChanged;
  final ZenithThemeColors theme;
  const _BitOpsRow({
    required this.input,
    required this.base,
    required this.onChanged,
    required this.theme,
  });
  @override
  Widget build(BuildContext context) {
    final radix = {'BIN': 2, 'OCT': 8, 'DEC': 10, 'HEX': 16}[base]!;
    final n = int.tryParse(input, radix: radix);
    String format(int value) => value.toRadixString(radix).toUpperCase();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _op('<<', () {
          if (n != null) onChanged(format(n << 1));
        }),
        _op('>>', () {
          if (n != null) onChanged(format(n >> 1));
        }),
        _op('AND', () {
          if (n != null) onChanged(format(n & 0xFF));
        }),
        _op('OR', () {
          if (n != null) onChanged(format(n | 0x100));
        }),
        _op('XOR', () {
          if (n != null) onChanged(format(n ^ 0xFF));
        }),
        _op('NOT', () {
          if (n != null) onChanged(format(~n & 0xFFFFFFFF));
        }),
      ],
    );
  }

  Widget _op(String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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

class _ProgrammerPad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onClear;
  final VoidCallback onBack;
  final ZenithThemeColors theme;
  final String base;
  const _ProgrammerPad({
    required this.onDigit,
    required this.onClear,
    required this.onBack,
    required this.theme,
    required this.base,
  });
  @override
  Widget build(BuildContext context) {
    final keys = base == 'HEX'
        ? [
            '7',
            '8',
            '9',
            '4',
            '5',
            '6',
            '1',
            '2',
            '3',
            '0',
            'A',
            'B',
            'C',
            'D',
            'E',
            'F',
          ]
        : (base == 'DEC'
              ? ['7', '8', '9', '4', '5', '6', '1', '2', '3', '0']
              : (base == 'OCT'
                    ? ['7', '1', '2', '3', '4', '5', '6', '0']
                    : ['1', '0']));
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _padBtn('C', onClear, color: GlassColors.accentPink),
            ),
            const SizedBox(width: 6),
            Expanded(child: _padBtn('⌫', onBack, color: theme.secondary)),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: keys
              .map(
                (k) => SizedBox(
                  width: 56,
                  height: 44,
                  child: _padBtn(k, () => onDigit(k), color: theme.secondary),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _padBtn(String label, VoidCallback onTap, {Color? color}) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: GlassTextStyles.bodyLarge.copyWith(
            color: color ?? GlassColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ============================================
// EQUATION SOLVER
// ============================================
class EquationScreen extends StatefulWidget {
  const EquationScreen({super.key});
  @override
  State<EquationScreen> createState() => _EquationScreenState();
}

class _EquationScreenState extends State<EquationScreen> {
  String _degree = '2';
  final _aCtl = TextEditingController(text: '1');
  final _bCtl = TextEditingController(text: '-3');
  final _cCtl = TextEditingController(text: '2');
  final _dCtl = TextEditingController(text: '0');
  String _result = '';
  String _details = '';

  @override
  void dispose() {
    _aCtl.dispose();
    _bCtl.dispose();
    _cCtl.dispose();
    _dCtl.dispose();
    super.dispose();
  }

  void _solve() {
    final values = [
      _aCtl.text,
      _bCtl.text,
      _cCtl.text,
      _dCtl.text,
    ].map((value) => double.tryParse(value.trim())).toList();
    if (values.any((value) => value == null || !value.isFinite)) {
      setState(() {
        _result = 'Invalid coefficients';
        _details = 'Enter finite numeric values';
      });
      return;
    }
    final a = values[0]!;
    final b = values[1]!;
    final c = values[2]!;
    final d = values[3]!;
    if (_degree == '2') {
      if (a == 0) {
        setState(() {
          _result = 'Not quadratic';
          _details = 'a cannot be 0';
        });
        return;
      }
      final disc = b * b - 4 * a * c;
      if (disc < 0) {
        final real = -b / (2 * a);
        final imag = math.sqrt(-disc) / (2 * a);
        setState(() {
          _result = 'Complex roots';
          _details =
              'x₁ = ${real.toStringAsFixed(4)} + ${imag.toStringAsFixed(4)}i\nx₂ = ${real.toStringAsFixed(4)} - ${imag.toStringAsFixed(4)}i';
        });
        return;
      }
      final sqrtD = math.sqrt(disc);
      final x1 = (-b + sqrtD) / (2 * a);
      final x2 = (-b - sqrtD) / (2 * a);
      setState(() {
        _result =
            'x₁ = ${x1.toStringAsFixed(6)}\nx₂ = ${x2.toStringAsFixed(6)}';
        _details = 'Discriminant = ${disc.toStringAsFixed(4)}';
      });
    } else {
      if (a == 0) {
        setState(() {
          _result = 'Not cubic';
          _details = 'a cannot be 0';
        });
        return;
      }
      final roots = _solveCubic(a, b, c, d);
      setState(() {
        _result = roots
            .map((r) {
              if (r is num) return r.toStringAsFixed(6);
              return r.toString();
            })
            .join('\n');
        _details = '';
      });
    }
  }

  List<Object> _solveCubic(double a, double b, double c, double d) {
    b /= a;
    c /= a;
    d /= a;
    final p = (3 * c - b * b) / 3;
    final q = (2 * b * b * b - 9 * b * c + 27 * d) / 27;
    final shift = b / 3;
    if (p.abs() < 1e-9) {
      if (q.abs() < 1e-9) return [(-shift)];
      return [_cbrt(-q) - shift];
    }
    final disc = q * q / 4 + p * p * p / 27;
    if (disc > 0) {
      final sd = math.sqrt(disc);
      final u = _cbrt(-q / 2 + sd);
      final v = _cbrt(-q / 2 - sd);
      return [u + v - shift];
    }
    final r = math.sqrt(-p * p * p / 27);
    final phi = math.acos((-q / (2 * r)).clamp(-1.0, 1.0).toDouble());
    final m = 2 * _cbrt(r);
    return [
      m * math.cos(phi / 3) - shift,
      m * math.cos((phi + 2 * math.pi) / 3) - shift,
      m * math.cos((phi + 4 * math.pi) / 3) - shift,
    ];
  }

  static double _cbrt(double x) {
    return x < 0
        ? -math.pow(-x, 1 / 3).toDouble()
        : math.pow(x, 1 / 3).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return BaseCalculatorScreen(
      title: 'EQUATIONS',
      subtitle: 'QUADRATIC / CUBIC',
      icon: LucideIcons.functionSquare,
      body: (context, provider, theme) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: ['2', '3'].map((d) {
                final sel = _degree == d;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _degree = d),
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
                          color: sel
                              ? theme.secondary
                              : GlassColors.glassBorder,
                        ),
                      ),
                      child: Text(
                        d == '2' ? 'QUADRATIC' : 'CUBIC',
                        style: GlassTextStyles.labelSmall.copyWith(
                          color: sel
                              ? theme.secondary
                              : GlassColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _coefField('a', _aCtl, theme),
            const SizedBox(height: 8),
            _coefField('b', _bCtl, theme),
            const SizedBox(height: 8),
            _coefField('c', _cCtl, theme),
            if (_degree == '3') ...[
              const SizedBox(height: 8),
              _coefField('d', _dCtl, theme),
            ],
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _solve,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(
                'SOLVE',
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _result.isEmpty
                        ? 'Enter coefficients and tap SOLVE'
                        : _result,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: theme.secondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (_details.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(_details, style: GlassTextStyles.bodySmall),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _coefField(
    String label,
    TextEditingController ctl,
    ZenithThemeColors theme,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            label,
            style: GlassTextStyles.titleSmall.copyWith(
              color: theme.secondary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: ctl,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            style: GlassTextStyles.bodyLarge.copyWith(
              color: GlassColors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              isDense: true,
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
          ),
        ),
      ],
    );
  }
}
