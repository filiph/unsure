import 'package:test/test.dart';
import 'package:unsure/unsure.dart';

void main() {
  group('NapkinParser and multi-statement execution', () {
    const parser = NapkinParser();

    test('evaluates simple deterministic semicolon assignments', () {
      final napkin = parser.parse('bar = 1; baz = 0; baz = 42');
      expect(napkin.isStochastic, isFalse);

      final result = napkin.run();
      expect(result.simple, '42');
      expect(result.variables['bar']!.simple, '1.00');
      expect(result.variables['baz']!.simple, '42');
    });

    test('evaluates bare expression as final statement', () {
      final napkin = parser.parse('revenue = 100; cost = 40; revenue - cost');
      expect(napkin.isStochastic, isFalse);

      final result = napkin.run();
      expect(result.simple, '60');
      expect(result.verbose, 'revenue = 100\ncost = 40\n60');
      final bare = parser.parse('1 + 2').run();
      expect(bare.verbose, bare.simple);
    });

    test('matches complete identifiers before resolving built-ins', () {
      final result = parser.parse('''
        cost = 10; cost_total = cost * 2
        m = 5; p = 2; t = 3
        cost_total + min(m, 6) + max(p, t) + pi * p - tau
      ''').run();
      expect(result.finalDeterministicValue, closeTo(28, 1e-10));
    });

    test('ignores trailing comments including embedded statements', () {
      final result = parser.parse('x = 42\n // note; x = 1\n# end').run();
      expect(result.finalDeterministicValue, 42);
    });

    test('reassignment does not affect classification across runs', () {
      final napkin = parser.parse('x = 10; y = x * 1~2; x = 0; y - y');
      for (var i = 0; i < 2; i++) {
        expect(napkin.isStochastic, isTrue);
        final result = napkin.run(iterations: 100);
        expect(result.variables['x']!.deterministicValue, 0);
        expect(result.variables['y']!.isStochastic, isTrue);
        expect(result.finalResult!.isDegenerate, isTrue);
        expect(result.verbose, endsWith('\n0'));
      }
    });

    test('reassignment preserves earlier bindings during evaluation', () {
      final sampled = parser.parse('x = 1; y = x * 1~2; x = 0; (y - y) / 0');
      expect(
          sampled.run(iterations: 100).finalResult!.singleInvalidValue, isNaN);

      final zero = parser.parse('x = 0; y = x * 1~2; x = 1; y / 0');
      expect(zero.run().finalDeterministicValue, 0);
    });

    test('reports the offending distribution operator in assignments', () {
      final failure = parser.parse('x = 1~2; y = 10 +- x');
      expect(failure.failedVariableName, 'y');
      expect(failure.failurePosition, 3);
      expect(failure.failureMessage, contains('stochastic end'));
    });

    test('requires positive iteration counts', () {
      final napkin = parser.parse('1~2');
      expect(() => napkin.run(iterations: 0), throwsArgumentError);
      expect(() => napkin.run(iterations: -1), throwsArgumentError);
      expect(napkin.run(iterations: 1).finalResult!.isDegenerate, isTrue);
    });

    test('evaluates multiline napkin with comments', () {
      final napkin = parser.parse('''
        // Napkin notes for planning
        users = 1000
        conversion = 5%
        arpu = 20
        // Calculate projected revenue
        revenue = users * conversion * arpu
      ''');

      expect(napkin.isStochastic, isFalse);
      final result = napkin.run();
      expect(result.simple, '1,000');
      expect(result.variables['revenue']!.simple, '1,000');
    });

    test('preserves correlated variable sampling in Monte Carlo simulation',
        () {
      // In correlated sampling, (x - x) on each Monte Carlo iteration MUST be 0.
      final napkin = parser.parse('x = 10~20; diff = x - x');
      expect(napkin.isStochastic, isTrue);

      final result = napkin.run(iterations: 10000);
      expect(result.simple, '0');
      expect(result.finalResult!.isDegenerate, isTrue);
    });

    test('evaluates joint stochastic napkin distribution', () {
      final napkin = parser.parse('''
        revenue = 50~60K
        cost = 20~30K
        profit = revenue - cost
      ''');

      expect(napkin.isStochastic, isTrue);
      final result = napkin.run(iterations: 10000);

      // profit should be roughly 20K~40K
      expect(result.simple, contains('~'));
      expect(result.finalResult!.with2StandardDeviations!.lower,
          greaterThan(15000));
      expect(
          result.finalResult!.with2StandardDeviations!.upper, lessThan(45000));
    });

    test('formats verbose output listing all variables', () {
      final napkin = parser.parse('a = 10; b = 20; c = a + b');
      final result = napkin.run();

      expect(result.verbose, equals('a = 10.0\nb = 20\nc = 30'));
    });

    test('captures syntax errors gracefully with position', () {
      final napkin = parser.parse('a = 10; b = 20 +');
      expect(napkin.wasFailure, isTrue);
      expect(napkin.failureBuffer, equals('20 +'));
      expect(napkin.failurePosition, greaterThan(0));

      final result = napkin.run();
      expect(result.wasFailure, isTrue);
      expect(result.simple, startsWith('Error:'));
    });
  });
}
