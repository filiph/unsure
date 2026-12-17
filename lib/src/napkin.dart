import 'dart:math';

import 'package:unsure/src/ast.dart';
import 'package:unsure/src/calculation.dart';
import 'package:unsure/src/formatter.dart';
import 'package:unsure/src/parser.dart';
import 'package:unsure/src/result.dart';

final RegExp _assignmentRegex =
    RegExp(r'^\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*(.+)$');

/// Context used during Napkin evaluation to bind and memoize variable values
/// per Monte Carlo iteration, preserving correlation across variable references.
class NapkinContext implements VariableValueProvider {
  final Map<String, double> _values = {};

  void setValue(String name, double value) {
    _values[name] = value;
  }

  @override
  double? getValue(String name) => _values[name];

  void clear() {
    _values.clear();
  }
}

/// A single named assignment `variable = formula` in a [Napkin].
class NapkinAssignment {
  final String name;
  final FormulaAst formula;

  const NapkinAssignment(this.name, this.formula);

  bool get isStochastic => formula.isStochastic;
}

/// A multi-statement calculation document consisting of sequential [assignments]
/// and an optional [finalExpression].
class Napkin {
  final List<NapkinAssignment> assignments;
  final FormulaAst? finalExpression;
  final bool wasFailure;
  final String? failureMessage;
  final int failurePosition;
  final String failureBuffer;
  final String? failedVariableName;

  final NapkinContext _context;
  final Random? random;

  const Napkin({
    required this.assignments,
    this.finalExpression,
    this.wasFailure = false,
    this.failureMessage,
    this.failurePosition = 0,
    this.failureBuffer = '',
    this.failedVariableName,
    required NapkinContext context,
    this.random,
  }) : _context = context;

  /// Returns `true` if any assignment or final expression contains uncertainty
  /// and cannot be statically evaluated as deterministic.
  bool get isStochastic {
    if (finalExpression != null && finalExpression!.isStochastic) {
      return true;
    }
    for (final assignment in assignments) {
      if (assignment.isStochastic) return true;
    }
    return false;
  }

  /// Evaluates the Napkin either deterministically or through Monte Carlo simulation.
  NapkinResult run({int iterations = 100000}) {
    if (iterations <= 0) {
      throw ArgumentError.value(iterations, 'iterations', 'Must be positive');
    }
    _context.clear();
    try {
      return _evaluate(iterations);
    } finally {
      _context.clear();
    }
  }

  NapkinResult _evaluate(int iterations) {
    if (wasFailure) {
      return NapkinResult.failure(
        failureMessage: failureMessage,
        failurePosition: failurePosition,
        failureBuffer: failureBuffer,
        failedVariableName: failedVariableName,
      );
    }

    if (assignments.isEmpty && finalExpression == null) {
      return NapkinResult.deterministic(
        variables: const {},
        finalValue: 0.0,
      );
    }

    if (!isStochastic) {
      final varMap = <String, NapkinVariableResult>{};
      for (final assignment in assignments) {
        final val = assignment.formula.emit();
        _context.setValue(assignment.name, val);
        varMap[assignment.name] = NapkinVariableResult.deterministic(
          assignment.name,
          val,
        );
      }

      double finalVal;
      if (finalExpression != null) {
        finalVal = finalExpression!.emit();
      } else if (assignments.isNotEmpty) {
        finalVal = varMap[assignments.last.name]!.deterministicValue!;
      } else {
        finalVal = 0.0;
      }

      return NapkinResult.deterministic(
        variables: varMap,
        finalValue: finalVal,
        hasFinalExpression: finalExpression != null,
      );
    }

    // Stochastic evaluation via Monte Carlo simulation with per-iteration memoization.
    final bindings = {for (final a in assignments) a.name: a};
    final varSamples = <String, List<double>>{
      for (final a in bindings.values)
        if (a.isStochastic) a.name: List<double>.filled(iterations, 0.0),
    };
    final finalSamples = List<double>.filled(iterations, 0.0);

    for (var i = 0; i < iterations; i++) {
      _context.clear();
      for (final assignment in assignments) {
        final val = assignment.formula.emit();
        _context.setValue(assignment.name, val);
        varSamples[assignment.name]?[i] = val;
      }

      if (finalExpression != null) {
        finalSamples[i] = finalExpression!.emit();
      } else if (assignments.isNotEmpty) {
        finalSamples[i] = _context.getValue(assignments.last.name)!;
      }
    }

    final varMap = <String, NapkinVariableResult>{};
    for (final name in bindings.keys) {
      final samples = varSamples[name];
      varMap[name] = samples == null
          ? NapkinVariableResult.deterministic(name, _context.getValue(name)!)
          : NapkinVariableResult.stochastic(
              name, Calculation.computeResult(samples));
    }

    final finalResult = Calculation.computeResult(finalSamples);

    return NapkinResult.stochastic(
      variables: varMap,
      finalResult: finalResult,
      hasFinalExpression: finalExpression != null,
    );
  }
}

/// A parsed variable result within a [NapkinResult].
class NapkinVariableResult {
  final String name;
  final double? deterministicValue;
  final Result? stochasticResult;
  final bool isStochastic;

  const NapkinVariableResult.deterministic(this.name, this.deterministicValue)
      : stochasticResult = null,
        isStochastic = false;

  const NapkinVariableResult.stochastic(this.name, this.stochasticResult)
      : deterministicValue = null,
        isStochastic = true;

  String get simple {
    if (!isStochastic) {
      final val = deterministicValue!;
      final formatter =
          Formatter(val == 0 ? [0.0, 1.0] : [val, val * 0.95, val * 1.05]);
      return formatter.format(val);
    }
    return stochasticResult!.simple;
  }
}

/// The result of evaluating a [Napkin].
class NapkinResult {
  final bool hasFinalExpression;
  final Map<String, NapkinVariableResult> variables;
  final double? finalDeterministicValue;
  final Result? finalResult;
  final bool isStochastic;
  final bool wasFailure;
  final String? failureMessage;
  final int failurePosition;
  final String failureBuffer;
  final String? failedVariableName;

  const NapkinResult.deterministic({
    required this.variables,
    required double finalValue,
    this.hasFinalExpression = false,
  })  : finalDeterministicValue = finalValue,
        finalResult = null,
        isStochastic = false,
        wasFailure = false,
        failureMessage = null,
        failurePosition = 0,
        failureBuffer = '',
        failedVariableName = null;

  const NapkinResult.stochastic({
    required this.variables,
    required Result this.finalResult,
    this.hasFinalExpression = false,
  })  : finalDeterministicValue = null,
        isStochastic = true,
        wasFailure = false,
        failureMessage = null,
        failurePosition = 0,
        failureBuffer = '',
        failedVariableName = null;

  const NapkinResult.failure({
    this.failureMessage,
    this.failurePosition = 0,
    this.failureBuffer = '',
    this.failedVariableName,
  })  : hasFinalExpression = false,
        variables = const {},
        finalDeterministicValue = null,
        finalResult = null,
        isStochastic = false,
        wasFailure = true;

  /// Returns the simple string representation of the final evaluated result.
  String get simple {
    if (wasFailure) {
      return 'Error: $failureMessage';
    }
    if (!isStochastic) {
      final val = finalDeterministicValue ?? 0.0;
      final formatter =
          Formatter(val == 0 ? [0.0, 1.0] : [val, val * 0.95, val * 1.05]);
      return formatter.format(val);
    }
    return finalResult!.simple;
  }

  /// Formats all evaluated variables and the final expression for verbose output.
  String get verbose {
    if (wasFailure) {
      return 'Error: $failureMessage';
    }

    final buf = StringBuffer();
    for (final entry in variables.entries) {
      buf.writeln('${entry.key} = ${entry.value.simple}');
    }
    if (hasFinalExpression) buf.writeln(simple);
    return buf.toString().trimRight();
  }
}

/// Parses multi-statement text into a [Napkin].
class NapkinParser {
  final Random? random;

  const NapkinParser({this.random});

  /// Parses [text] containing one or more statements separated by newlines or semicolons.
  Napkin parse(String text) {
    final context = NapkinContext();

    // Split text into candidate statements by newline or semicolon.
    final rawLines = text.split(RegExp(r'[\r\n]+'));
    final candidates = <String>[];

    for (final line in rawLines) {
      final parts = line.split(';');
      for (final part in parts) {
        final trimmed = part.trim();
        if (trimmed.startsWith('//') || trimmed.startsWith('#')) break;
        if (trimmed.isNotEmpty) {
          candidates.add(trimmed);
        }
      }
    }

    if (candidates.isEmpty) {
      return Napkin(
        assignments: const [],
        context: context,
        random: random,
      );
    }

    final assignments = <NapkinAssignment>[];
    final variables = <FormulaAst>[];
    FormulaAst? finalExpression;

    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      final isLast = (i == candidates.length - 1);

      final match = _assignmentRegex.firstMatch(candidate);
      if (match == null && !isLast) continue;
      final varName = match?.group(1);
      final source = match?.group(2)?.trim() ?? candidate;
      final formulaParser = FormulaParser(
        variables: variables,
        random: random,
        valueProvider: context,
      );

      Napkin failure(String? message, int position) => Napkin(
            assignments: assignments,
            wasFailure: true,
            failureMessage: message,
            failurePosition: position,
            failureBuffer: source,
            failedVariableName: varName,
            context: context,
            random: random,
          );

      final FormulaAst formula;
      try {
        formula = formulaParser.parseString(source, name: varName);
      } on RangeBoundError catch (error) {
        return failure(error.message, error.position);
      }
      if (formula.wasFailure) {
        return failure(formula.failureMessage, formula.failurePosition);
      }
      if (varName == null) {
        finalExpression = formula;
      } else {
        assignments.add(NapkinAssignment(varName, formula));
        variables.add(formula);
      }
    }

    return Napkin(
      assignments: assignments,
      finalExpression: finalExpression,
      context: context,
      random: random,
    );
  }
}
