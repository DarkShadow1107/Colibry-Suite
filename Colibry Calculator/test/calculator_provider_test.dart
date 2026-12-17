import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_calculator/providers/calculator_provider.dart';
import 'package:zenith_calculator/services/currency_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('unary minus has lower precedence than power', () {
    final calculator = CalculatorProvider();

    calculator.inputOperator('-');
    calculator.inputNumber('2');
    calculator.inputOperator('^');
    calculator.inputNumber('2');
    calculator.evaluate();

    expect(calculator.result, '-4');
  });

  test('unary minus is accepted in a power exponent', () {
    final calculator = CalculatorProvider();

    calculator.inputNumber('2');
    calculator.inputOperator('^');
    calculator.inputOperator('-');
    calculator.inputNumber('2');
    calculator.evaluate();

    expect(calculator.result, '0.25');
  });

  test('power remains right associative', () {
    final calculator = CalculatorProvider();

    calculator.inputNumber('2');
    calculator.inputOperator('^');
    calculator.inputNumber('3');
    calculator.inputOperator('^');
    calculator.inputNumber('2');
    calculator.evaluate();

    expect(calculator.result, '512');
  });

  test('tiny results remain nonzero when reused in an expression', () {
    final calculator = CalculatorProvider();
    addTearDown(calculator.dispose);
    calculator.inputNumber('1');
    calculator.inputOperator('÷');
    for (final digit in '10000000000000'.split('')) {
      calculator.inputNumber(digit);
    }
    calculator.evaluate();
    expect(double.parse(calculator.result), closeTo(1e-13, 1e-25));
    calculator.inputOperator('×');
    for (final digit in '10000000000000'.split('')) {
      calculator.inputNumber(digit);
    }
    calculator.evaluate();
    expect(double.parse(calculator.result), closeTo(1, 1e-12));
  });

  test('percent records the displayed result as one history entry', () {
    final calculator = CalculatorProvider();
    addTearDown(calculator.dispose);
    calculator.inputNumber('5');
    calculator.inputNumber('0');
    calculator.percentage();

    expect(calculator.result, '0.5');
    expect(calculator.history.single.result, '0.5');
    expect(calculator.history.single.expression, '(50)%');
  });

  test('changing the operator removes an unfinished unary negation', () {
    final calculator = CalculatorProvider();
    addTearDown(calculator.dispose);
    calculator.inputNumber('2');
    calculator.inputOperator('^');
    calculator.inputOperator('-');
    calculator.inputOperator('×');
    calculator.inputNumber('3');
    calculator.evaluate();

    expect(calculator.result, '6');
  });

  test('chained calculations and memory keep unrounded precision', () {
    final calculator = CalculatorProvider();
    addTearDown(calculator.dispose);
    calculator.inputNumber('1');
    calculator.inputOperator('÷');
    calculator.inputNumber('3');
    calculator.evaluate();
    calculator.memoryAdd();
    expect(calculator.memory, 1 / 3);
    expect(calculator.history, hasLength(1));
    calculator.inputOperator('×');
    calculator.inputNumber('3');
    calculator.evaluate();
    expect(calculator.result, '1');
    calculator.clear();
    calculator.memoryAdd();
    expect(calculator.memory, 1 / 3);
  });

  test(
    'force refresh fetches new rates and retains cached rates on failure',
    () async {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        if (requests == 3) return http.Response('', 503);
        return http.Response('{"rates":{"USD":$requests}}', 200);
      });
      addTearDown(client.close);

      final first = await CurrencyService.fetchRates('EUR', client: client);
      expect(first.rates['USD'], 1);
      await CurrencyService.fetchRates('EUR', client: client);
      expect(requests, 1);
      final second = await CurrencyService.fetchRates(
        'EUR',
        force: true,
        client: client,
      );
      expect(second.rates['USD'], 2);
      final offline = await CurrencyService.fetchRates(
        'EUR',
        force: true,
        client: client,
      );
      expect(offline.rates['USD'], 2);
      expect(offline.checkedAt, second.checkedAt);
      expect(offline.refreshFailed, isTrue);
    },
  );
}
