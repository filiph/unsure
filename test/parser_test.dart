import 'package:test/test.dart';
import 'package:unsure/src/ast.dart';
import 'package:unsure/src/parser.dart';

void main() {
  group('parser with no variables', () {
    late FormulaParser parser;

    setUp(() {
      parser = FormulaParser();
    });

    test('no uncertainty', () {
      var formula = parser.parseString('1 + 2');

      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 3);
      // Once again, to see that this is consistent.
      expect(formula.emit(), 3);
    });

    test('correct operator precedence', () {
      var formula = parser.parseString('1 + 2 * 5');

      expect(formula.emit(), 11);
    });

    test('parses first - (minus) correctly', () {
      var formula = parser.parseString('-100~-10');

      expect(formula.isStochastic, isTrue);
      expect(formula.emit(), isNegative);
    });

    test('range produces different numbers', () {
      var formula = parser.parseString('1~2');

      expect(formula.isStochastic, isTrue);

      var a = formula.emit();
      var b = formula.emit();
      expect(a, isNot(b));
    });

    test('range has precedence over multiplication', () {
      var formula = parser.parseString('1000*1~2');

      var a = formula.emit();
      expect(a, greaterThan(500));
    });

    test('parses ndist', () {
      var formula = parser.parseString('1000+-5');

      expect(formula.isStochastic, isTrue);
      var a = formula.emit();
      expect(a, closeTo(1000, 20));
    });

    test('parses Python-style exponentiation', () {
      var formula = parser.parseString('3**2');

      expect(formula.emit(), 9);
    });

    test('parses sine function of constant', () {
      var formula = parser.parseString('sin(0)');

      var a = formula.emit();
      expect(a, equals(0));
      expect(formula.isStochastic, isFalse);
    });

    test('parses sine function of a more complicated expression', () {
      var formula = parser.parseString('sin(1~2 + 4 ^ 1)');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isTrue);
    });

    test('parses sine function followed by something else', () {
      var formula = parser.parseString('sin(0) * 100');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 0);
    });

    test('parses sine function prepended by something else', () {
      var formula = parser.parseString('100 * sin(0)');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 0);
    });

    test('parses sqrt', () {
      var formula = parser.parseString('sqrt(4)');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 2);
    });

    test('parses %', () {
      var formula = parser.parseString('10%');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 0.1);
    });

    test('parses abs function', () {
      var formula = parser.parseString('abs(-42)');
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 42);
    });

    test('function calls bind before negation, ranges and suffixes', () {
      expect(parser.parseString('-abs(-5)').emit(), -5);
      expect(parser.parseString('-exp(0)').emit(), -1);
      expect(parser.parseString('round(2.1)K').emit(), 2000);
      expect(parser.parseString('floor(1.5)~ceil(4.2)').emit(),
          inInclusiveRange(1, 5));
    });

    test('parses exp function', () {
      var formula = parser.parseString('exp(0)');
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 1);
    });

    test('parses floor, ceil, round functions', () {
      expect(parser.parseString('floor(4.9)').emit(), 4);
      expect(parser.parseString('ceil(4.1)').emit(), 5);
      expect(parser.parseString('round(4.6)').emit(), 5);
    });

    test('parses log and ln functions', () {
      expect(parser.parseString('log(e)').emit(), closeTo(1, 0.0001));
      expect(parser.parseString('ln(e)').emit(), closeTo(1, 0.0001));
      expect(parser.parseString('log10(1000)').emit(), closeTo(3, 0.0001));
    });

    test('parses min and max functions', () {
      expect(parser.parseString('min(10, 20)').emit(), 10);
      expect(parser.parseString('max(10, 20)').emit(), 20);
      expect(parser.parseString('min(5 + 5, 2 * 3)').emit(), 6);
    });

    test('parses constants pi, tau, e', () {
      expect(parser.parseString('pi').emit(), closeTo(3.14159, 0.0001));
      expect(parser.parseString('tau').emit(), closeTo(6.28318, 0.0001));
      expect(parser.parseString('e').emit(), closeTo(2.71828, 0.0001));
      expect(parser.parseString('2 * pi').emit(), closeTo(6.28318, 0.0001));
    });

    test('parses K', () {
      var formula = parser.parseString('42K');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 42000);
    });

    test('parses M', () {
      var formula = parser.parseString('42M');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 42000000);
    });

    test('postfixes have meaningful precedence', () {
      var formula = parser.parseString('42K * -10%');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isFalse);
      expect(formula.emit(), 42000 * (-0.1));
    });

    test('K postfix plays well with ranges', () {
      // This means "10,000 to 20,000", not "10 to 20,000".
      var formula = parser.parseString('10~20K');

      expect(formula.emit, returnsNormally);
      expect(formula.isStochastic, isTrue);
      expect(formula.rootNode, isA<ConstantMultipleNode>());
      expect(formula.emit(), greaterThan(1000));
    });

    test('K postfix cannot be in front of the range operator', () {
      // This means "10,000 to 2,000,000". But it doesn't work.
      var formula = parser.parseString('10K~2M');

      expect(formula.wasFailure, isTrue);
    });

    group('provably deterministic terms', () {
      test('multiplication with zero is deterministic (0 * range)', () {
        var formula = parser.parseString('0 * 1~2');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 0);
      });

      test('multiplication with zero is deterministic (range * 0)', () {
        var formula = parser.parseString('12~15 * 0');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 0);
      });

      test('power with base 1 is deterministic (1 ^ range)', () {
        var formula = parser.parseString('1 ^ 1~2');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 1);
      });

      test('power with exponent 0 is deterministic (range ^ 0)', () {
        var formula = parser.parseString('(2~5) ^ 0');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 1);
      });

      test('division with numerator 0 is deterministic (0 / range)', () {
        var formula = parser.parseString('0 / 1~2');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 0);
      });

      test('constant multiple of 0 is deterministic', () {
        var formula = parser.parseString('(1~2) * 0%');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 0);
      });

      test('degenerate range N~N is deterministic', () {
        var formula = parser.parseString('5~5');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 5);
      });

      test('degenerate normal distribution N+-0 is deterministic', () {
        var formula = parser.parseString('5+-0');
        expect(formula.isStochastic, isFalse);
        expect(formula.emit(), 5);
      });
    });
  });
}
