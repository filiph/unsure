import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:unsure/unsure.dart';

void main() {
  group('CLI unsure executable', () {
    test('help exits with stdin open and shows valid examples', () async {
      final process = await Process.start(
        Platform.executable,
        ['bin/unsure.dart', '--help'],
      );
      addTearDown(() => process.kill());
      final output = await process.stdout
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      expect(await process.exitCode, 2);
      final examples = RegExp('"([^"]+)"').allMatches(output);
      expect(examples, hasLength(3));
      for (final example in examples) {
        expect(const NapkinParser().parse(example[1]!).wasFailure, isFalse);
      }
      final heredoc = output.split("<< 'EOF'").last.split('EOF').first;
      expect(const NapkinParser().parse(heredoc).wasFailure, isFalse);
    });

    test('reports nested range errors at the outer operator', () async {
      final process = await Process.run(
        Platform.executable,
        ['bin/unsure.dart', '(1~2)~5'],
      );
      expect(process.exitCode, 1);
      expect(process.stderr, contains('stochastic start'));
      expect(process.stderr, contains('  (1~2)~5\n       ^'));
    });

    test('outputs last variable value by default', () async {
      final process = await Process.run(
        Platform.executable,
        ['bin/unsure.dart', 'bar = 1; baz = 0; baz = 42'],
      );

      expect(process.exitCode, equals(0));
      expect(process.stdout.toString().trim(), equals('42'));
    });

    test('outputs final bare expression result', () async {
      final process = await Process.run(
        Platform.executable,
        ['bin/unsure.dart', 'a = 10; b = 20; a + b'],
      );

      expect(process.exitCode, equals(0));
      expect(process.stdout.toString().trim(), equals('30'));
    });

    test('supports verbose flag (-v) to output all variables', () async {
      final process = await Process.run(
        Platform.executable,
        ['bin/unsure.dart', '-v', 'a = 10; b = 20; c = a + b'],
      );

      expect(process.exitCode, equals(0));
      final output = process.stdout.toString().trim();
      expect(output, contains('a = 10.0'));
      expect(output, contains('b = 20'));
      expect(output, contains('c = 30'));
    });

    test('supports multi-line input via stdin', () async {
      final process = await Process.start(
        Platform.executable,
        ['bin/unsure.dart'],
      );

      process.stdin.writeln('revenue = 100');
      process.stdin.writeln('cost = 30');
      process.stdin.writeln('profit = revenue - cost');
      await process.stdin.close();

      final stdout = await process.stdout.transform(utf8.decoder).join();
      final exitCode = await process.exitCode;

      expect(exitCode, equals(0));
      expect(stdout.trim(), equals('70'));
    });

    test('exits with code 1 and error caret on syntax error', () async {
      final process = await Process.run(
        Platform.executable,
        ['bin/unsure.dart', 'a = 10; b = 20 +'],
      );

      expect(process.exitCode, equals(1));
      expect(process.stderr.toString(), contains('Parse error'));
      expect(process.stderr.toString(), contains('^'));
    });
  });
}
