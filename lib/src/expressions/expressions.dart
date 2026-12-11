library;

import 'package:meta/meta.dart';
import 'package:petitparser/petitparser.dart';
import 'package:quiver/core.dart';

import 'parser.dart';

class Identifier {
  Identifier(this.name) {
    assert(name != 'null');
    assert(name != 'false');
    assert(name != 'true');
    assert(name != 'this');
  }

  final String name;

  @override
  String toString() => name;
}

abstract class Expression {
  String toTokenString();

  static final ExpressionParser _parser = ExpressionParser();
  static final Parser<Expression> _endParser = _parser.expression.end();

  /// Parsed expressions by source. Expressions are immutable, and the same
  /// sources are parsed over and over when templates and widgets rebuild.
  static final Map<String, Expression?> _cache = {};
  static const _cacheLimit = 2048;

  static Expression? tryParse(String formattedString) {
    if (_cache.containsKey(formattedString)) {
      return _cache[formattedString];
    }

    final result = _endParser.parse(formattedString);
    final expression = result is Success ? result.value : null;
    if (_cache.length >= _cacheLimit) {
      _cache.remove(_cache.keys.first);
    }
    _cache[formattedString] = expression;
    return expression;
  }

  static Expression parse(String formattedString) =>
      tryParse(formattedString) ?? _endParser.parse(formattedString).value;
}

abstract class SimpleExpression implements Expression {
  @override
  String toTokenString() => toString();
}

abstract class CompoundExpression implements Expression {
  @override
  String toTokenString() => '($this)';
}

@immutable
class Literal extends SimpleExpression {
  Literal(
    this.value, [
    String? raw,
  ]) : raw = raw ?? (value is String ? '"$value"' /*TODO escape*/ : '$value');

  final dynamic value;
  final String raw;

  @override
  String toString() => raw;

  @override
  int get hashCode => value.hashCode;

  @override
  bool operator ==(Object other) => other is Literal && other.value == value;
}

class Variable extends SimpleExpression {
  Variable(this.identifier);

  final Identifier identifier;

  @override
  String toString() => '$identifier';
}

class ThisExpression extends SimpleExpression {}

class MemberExpression extends SimpleExpression {
  MemberExpression(
    this.object,
    this.property, {
    this.nullable = false,
  });

  final bool nullable;
  final Expression object;
  final Identifier property;

  @override
  String toString() => '${object.toTokenString()}.$property';
}

class IndexExpression extends SimpleExpression {
  IndexExpression(
    this.object,
    this.index, {
    this.nullable = false,
  });

  final bool nullable;
  final Expression index;
  final Expression object;

  @override
  String toString() => '${object.toTokenString()}[$index]';
}

class CallExpression extends SimpleExpression {
  CallExpression(
    this.callee,
    this.arguments, {
    this.nullable = false,
  });

  final List<Expression> arguments;
  final Expression callee;
  final bool nullable;

  @override
  String toString() => '${callee.toTokenString()}(${arguments.join(', ')})';
}

class UnaryExpression extends SimpleExpression {
  UnaryExpression(
    this.operator,
    this.argument, {
    this.prefix = true,
  });

  final String operator;

  final Expression argument;

  final bool prefix;

  @override
  String toString() => '$operator$argument';
}

@immutable
class BinaryExpression extends CompoundExpression {
  BinaryExpression(
    this.operator,
    this.left,
    this.right,
  );

  final String operator;
  final Expression left;
  final Expression right;

  static int precedenceForOperator(String operator) =>
      ExpressionParser.binaryOperations[operator]!;

  int get precedence => precedenceForOperator(operator);

  @override
  int get hashCode => hash3(left, operator, right);

  @override
  bool operator ==(Object other) =>
      other is BinaryExpression &&
      other.left == left &&
      other.operator == operator &&
      other.right == right;

  @override
  String toString() {
    final l = (left is BinaryExpression &&
            (left as BinaryExpression).precedence < precedence)
        ? '($left)'
        : '$left';
    final r = (right is BinaryExpression &&
            (right as BinaryExpression).precedence < precedence)
        ? '($right)'
        : '$right';
    return '$l$operator$r';
  }
}

class ConditionalExpression extends CompoundExpression {
  ConditionalExpression(
    this.test,
    this.consequent,
    this.alternate,
  );

  final Expression test;
  final Expression consequent;
  final Expression alternate;

  @override
  String toString() => '$test ? $consequent : $alternate';
}
