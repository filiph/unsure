import 'dart:math';

import 'package:petitparser/petitparser.dart';
import 'package:unsure/src/ast.dart';
import 'package:unsure/src/normal_distribution.dart';
import 'package:unsure/src/range.dart';

// ignore_for_file: omit_local_variable_types

Parser<String> _stringIgnoreCase(String str) {
  return str
      .split('')
      .map((c) {
        final lower = c.toLowerCase();
        final upper = c.toUpperCase();
        if (lower != upper) {
          return pattern('$lower$upper');
        }
        return char(c);
      })
      .toSequenceParser()
      .flatten();
}

class FormulaParser {
  /// Pre-existing variables. For example, this formula may be merely
  /// `x + 1~2`, where `x` is defined elsewhere.
  final Map<String, FormulaAst> variables;

  /// Optional value provider for runtime variable evaluation (e.g. inside a Napkin).
  final VariableValueProvider? valueProvider;

  /// The cached instance of the parser.
  Parser? _formulaParser;

  /// A [Random] instance that can be injected so that the same formula
  /// always produces the same result.
  final Random? random;

  FormulaParser(
      {Iterable<FormulaAst> variables = const [],
      this.random,
      this.valueProvider})
      : variables = _extractVariableMap(variables);

  /// Construct the parser, with caching.
  Parser get formulaParser {
    if (_formulaParser != null) return _formulaParser!;

    // Start the arithmetic parser.
    // The following is taken from `package:petitparser` README.
    final builder = ExpressionBuilder<AstNode>();

    // Variables have the highest priority.
    // Take every variable and make a string parser from it.
    final identifierEnd = pattern('a-zA-Z0-9_').not();
    final names = variables.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final variableParsers = names
        .map((key) => string(key).skip(after: identifierEnd).trim().map(
            (value) => VariableNode(key, variables[key]!,
                valueProvider: valueProvider)))
        .toList(growable: false);

    // Numbers and parenthesis are just a tad down from variables.
    final Parser<AstNode> numberParser = digit()
        .plus()
        .seq(char('.').seq(digit().plus()).optional())
        .flatten()
        .trim()
        .map((a) => NumberNode(double.parse(a)));

    // Built-in constants (pi, tau, e)
    Parser<NumberNode> constant(String name, double value) =>
        _stringIgnoreCase(name)
            .skip(after: identifierEnd)
            .trim()
            .map((_) => NumberNode(value));

    // Multi-argument functions: min(a, b), max(a, b)
    final minParser = _stringIgnoreCase('min(')
        .trim()
        .seq(builder.loopback)
        .seq(char(',').trim())
        .seq(builder.loopback)
        .seq(char(')').trim())
        .map((values) =>
            MinFunctionNode(values[1] as AstNode, values[3] as AstNode));

    final maxParser = _stringIgnoreCase('max(')
        .trim()
        .seq(builder.loopback)
        .seq(char(',').trim())
        .seq(builder.loopback)
        .seq(char(')').trim())
        .map((values) =>
            MaxFunctionNode(values[1] as AstNode, values[3] as AstNode));

    // Primitives
    builder.primitive(numberParser);
    builder.primitive(minParser);
    builder.primitive(maxParser);
    for (final parser in variableParsers) {
      builder.primitive(parser);
    }
    builder.primitive(constant('pi', pi));
    builder.primitive(constant('tau', pi * 2));
    builder.primitive(constant('e', e));
    builder.group().wrapper<String, String>(
          char('(').trim(),
          char(')').trim(),
          (l, a, r) => ParensNode(a),
        );

    _registerFunctions(builder);

    // negation is a prefix operator
    builder.group().prefix<String>(
          char('-').trim(),
          (op, a) => NegativeNode(a),
        );

    // The range operator is left associative and very high-priority.
    builder.group().left(char('~').token().trim(), (a, op, b) {
      if (a.isStochastic) {
        throw RangeBoundError(op.start, 'start');
      }
      if (b.isStochastic) {
        throw RangeBoundError(op.start, 'end');
      }
      final aValue = a.emit();
      final bValue = b.emit();
      if (aValue == bValue) {
        print('Warning: range $aValue~$bValue is auto-converted to just '
            'the value $aValue.');
        return NumberNode(aValue);
      }
      final range = Range(aValue, bValue, random: random);
      return RangeNode(range);
    });

    // The normal distribution operator is left associative
    // and very high-priority. Example: 10+-2
    builder.group().left(
        [string('+-'), char('±')].toChoiceParser().token().trim(), (a, op, b) {
      if (a.isStochastic) {
        throw RangeBoundError(op.start, 'start');
      }
      if (b.isStochastic) {
        throw RangeBoundError(op.start, 'end');
      }
      final aValue = a.emit();
      final bValue = b.emit();
      if (bValue == 0) {
        print('Warning: range $aValue+-$bValue is auto-converted to just '
            'the value $aValue.');
        return NumberNode(aValue);
      }
      final ndist = NormalDistribution(aValue, bValue, random: random);
      return NormalDistributionNode(ndist);
    });

    // The % postfix (just divides by 100).
    builder.group()
      ..postfix(char('%').trim(), (a, op) => ConstantMultipleNode(a, 1 / 100))
      ..postfix(pattern('kK').trim(), (a, op) => ConstantMultipleNode(a, 1000))
      ..postfix(
          pattern('mM').trim(), (a, op) => ConstantMultipleNode(a, 1000000));

    // power is right-associative
    builder.group().right<String>(
          [char('^'), string('**')]
              .toChoiceParser(failureJoiner: selectFarthestJoined)
              .trim(),
          (a, op, b) => MathPowerNode(a, b),
        );

    // multiplication and addition are left-associative
    builder.group()
      ..left<String>(
        [char('*'), char('×'), char('·')]
            .toChoiceParser(failureJoiner: selectFarthestJoined)
            .trim(),
        (a, op, b) => MultiplicationNode(a, b),
      )
      ..left<String>(
        [char('/'), char('÷')]
            .toChoiceParser(failureJoiner: selectFarthestJoined)
            .trim(),
        (a, op, b) => DivisionNode(a, b),
      );
    builder.group()
      ..left<String>(
        char('+').trim(),
        (a, op, b) => AdditionNode(a, b),
      )
      ..left<String>(
        char('-').trim(),
        (a, op, b) => SubtractionNode(a, b),
      );

    _formulaParser = builder.build().end();
    return _formulaParser!;
  }

  static void _registerFunctions(ExpressionBuilder<AstNode> builder) {
    final group = builder.group();
    void register(String name, AstNode Function(AstNode) create) {
      group.wrapper(_stringIgnoreCase('$name(').trim(), char(')').trim(),
          (l, a, r) => create(a));
    }

    register('sqrt', SquareRootFunctionNode.new);
    register('sin', SineFunctionNode.new);
    register('cos', CosineFunctionNode.new);
    register('tan', TangentFunctionNode.new);
    register('abs', AbsFunctionNode.new);
    register('exp', ExpFunctionNode.new);
    register('log10', Log10FunctionNode.new);
    register('log', LogFunctionNode.new);
    register('ln', LogFunctionNode.new);
    register('floor', FloorFunctionNode.new);
    register('ceil', CeilFunctionNode.new);
    register('round', RoundFunctionNode.new);
  }

  /// Parses [string] (a mathematical formula) and returns the [FormulaAst].
  ///
  /// If [variables] are provided, their names can be used in the formula.
  /// The variables are other, formerly parsed [FormulaAst]s. They should
  /// be provided in definition order, so that later definitions of a formula
  /// with the same name will override earlier ones.
  ///
  /// If the formula should be its own variable, provide its [name].
  FormulaAst parseString(String string, {String? name}) {
    if (name != null) {
      if (name.isEmpty) {
        throw ArgumentError('Name of variable cannot be empty');
      }

      if (name.contains(' ')) {
        throw ArgumentError('Name of variable cannot have spaces in it: $name');
      }
    }

    final result = formulaParser.parse(string);

    return FormulaAst(
        result is Success ? result.value : null,
        result is Failure,
        result is Failure ? result.message : null,
        result.buffer,
        result.position,
        name: name);
  }

  /// Extracts [FormulaParser.variables] (a map) from the given [variables].
  /// If [variables] contains several formulas with the same [FormulaAst.name],
  /// then the latest one is use (later definitions override previous ones).
  ///
  /// This throws an [ArgumentError] if any of the [variables] has no name.
  static Map<String, FormulaAst> _extractVariableMap(
      Iterable<FormulaAst> variables) {
    final result = <String, FormulaAst>{};
    for (final variable in variables) {
      if (variable.name == null) {
        throw ArgumentError.notNull(
            'FormulaParser was constructed with a variable with '
            'no name: $variable');
      }
      if (variable.name!.isEmpty) {
        throw ArgumentError(
            'FormulaParser was constructed with a variable with '
            'an empty name');
      }

      result[variable.name!] = variable;
    }
    return result;
  }
}
