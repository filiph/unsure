import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:unsure/unsure.dart';

Future<void> main(List<String> args) async {
  exitCode = await run(args);
}

Future<int> run(List<String> args) async {
  final argParser = ArgParser();

  argParser
    ..addFlag('help',
        abbr: 'h', help: 'Print this help information.', negatable: false)
    ..addFlag('verbose',
        abbr: 'v',
        help: 'Show all evaluated variable assignments.',
        negatable: false)
    ..addFlag('percentiles',
        abbr: 'p',
        help: 'Show a table of percentiles for stochastic results.',
        negatable: false)
    ..addFlag('histogram',
        help: 'Show the histogram for stochastic results.', defaultsTo: false)
    ..addFlag('padding',
        help: 'Pads the result so it stands out more in the terminal.',
        defaultsTo: false);

  final ArgResults argResults;
  try {
    argResults = argParser.parse(args);
  } on FormatException catch (e) {
    stderr.writeln('Argument error: ${e.message}');
    stderr.writeln(argParser.usage);
    return 2;
  }

  var formulaString = argResults.rest.join(' ').trim();

  if (!argResults.flag('help') && formulaString.isEmpty && !stdin.hasTerminal) {
    formulaString = (await stdin.transform(utf8.decoder).join()).trim();
  }

  if (argResults['help'] || formulaString.isEmpty) {
    print(_help);
    print(argParser.usage);
    return 2;
  }

  final napkin = const NapkinParser().parse(formulaString);

  if (napkin.wasFailure) {
    stderr.writeln('Parse error: ${napkin.failureMessage}');
    if (napkin.failureBuffer.isNotEmpty) {
      stderr.writeln('  ${napkin.failureBuffer}');
      final position =
          napkin.failurePosition.clamp(0, napkin.failureBuffer.length);
      stderr.writeln('  ${' ' * position}^');
    }
    return 1;
  }

  final result = napkin.run();

  final output = argResults['verbose'] ? result.verbose : result.simple;

  if (argResults['padding']) {
    print('\n\t$output\n');
  } else {
    print(output);
  }

  if (argResults['histogram'] &&
      result.isStochastic &&
      result.finalResult != null &&
      !result.finalResult!.isInvalid &&
      result.finalResult!.histogram != null) {
    if (!argResults['padding']) {
      print('');
    }
    print('  Histogram:');
    print(result.finalResult!.histogram);
  }

  if (argResults['percentiles'] &&
      result.isStochastic &&
      result.finalResult != null &&
      !result.finalResult!.isInvalid) {
    print('Percentiles:');
    print(result.finalResult!.percentilesString);
  }

  return 0;
}

const _help = r'''
Calculate mathematical formulas with uncertainty and multi-statement variables.

Examples:
  $ unsure "4~6 * 1~2"
  $ unsure "revenue = 50~60k; cost = 20~30k; profit = revenue - cost"
  $ unsure -v "a = 10~20; b = 5~10; a + b"

Multi-line input via stdin / heredoc:
  $ unsure << 'EOF'
  users = 10~50k
  conv = 2~5%
  arpu = 10+-2
  users * conv * arpu
  EOF
''';
