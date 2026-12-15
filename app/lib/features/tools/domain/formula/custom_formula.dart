/// The custom-formula sandbox — arithmetic only, never code.
///
/// A user formula is a single arithmetic expression over declared variables.
/// The grammar has no statements, no assignment, no property access, no
/// indexing, no lambdas and no way to define a name — so nothing in here can
/// execute arbitrary code, no matter what text a restored backup or a paste
/// puts in front of it. Parsing and evaluation are one recursive walk over
/// the token stream: it cannot loop (the token list is finite), cannot reach
/// any API (only the whitelist below), and is depth-limited.
///
/// Allowed: decimal numbers, declared variable names, the constants `pi` and
/// `e`, the functions `sqrt abs min max pow exp ln log10 sin cos tan floor
/// ceil round`, the operators `+ - * / ^`, parentheses and commas.
///
/// Rejected (with a specific error, never silently): anything else —
/// `; = & | $ quotes brackets backticks`, unknown names, unknown functions,
/// wrong argument counts, unbalanced parentheses, division by zero, results
/// that are NaN or infinite, values outside a declared variable's bounds,
/// expressions over [kFormulaMaxExpressionLength] characters, and recursion
/// deeper than [kFormulaMaxDepth].
///
/// Pure Dart.
library;

import 'dart:math' as math;

/// Longest expression accepted (matches the DB column bound).
const int kFormulaMaxExpressionLength = 500;

/// Deep-nested-expression guard. A 500-char expression cannot legitimately
/// need more than this; deeper means adversarial input.
const int kFormulaMaxDepth = 48;

/// Functions a formula may call. Fixed and closed — user input cannot add to
/// it.
const Set<String> kFormulaFunctions = <String>{
  'sqrt',
  'abs',
  'min',
  'max',
  'pow',
  'exp',
  'ln',
  'log10',
  'sin',
  'cos',
  'tan',
  'floor',
  'ceil',
  'round',
};

/// Constants a formula may reference.
const Set<String> kFormulaConstants = <String>{'pi', 'e'};

/// Why a formula was refused. Each maps to one honest sentence.
enum FormulaError {
  empty,
  tooLong,
  unexpectedCharacter,
  unexpectedToken,
  unknownIdentifier,
  unknownFunction,
  wrongArgumentCount,
  unbalancedParentheses,
  missingValue,
  valueOutOfBounds,
  divisionByZero,
  notFinite,
  tooDeep,
}

/// A refusal, with a user-facing message. Never claims a value was produced.
class FormulaFailure {
  const FormulaFailure(this.error, this.message);

  final FormulaError error;
  final String message;

  @override
  String toString() => 'FormulaFailure(${error.name}: $message)';
}

/// The outcome of [evaluateFormula]: exactly one of value / failure.
class FormulaEvaluation {
  const FormulaEvaluation.value(double this.value) : failure = null;
  const FormulaEvaluation.fail(FormulaFailure this.failure) : value = null;

  /// The result, or null when [failure] is set.
  final double? value;

  /// The refusal, or null when [value] is set.
  final FormulaFailure? failure;

  bool get isValid => value != null;
}

/// One declared variable of a custom formula.
class FormulaVariable {
  const FormulaVariable({
    required this.key,
    required this.label,
    required this.unit,
    this.min,
    this.max,
  });

  /// Identifier used inside the expression (`width`, `load`, …). Must match
  /// the identifier rule and must not shadow a function or constant — the
  /// loader ([fromJson]) enforces that.
  final String key;

  /// Human label shown on the input field.
  final String label;

  /// Display unit shown next to the field (cosmetic — the parser is unitless
  /// and the expression sees the number as entered in this unit; dimensional
  /// analysis is explicitly not performed).
  final String unit;

  /// Inclusive bounds in the entered unit, or null for none.
  final double? min;
  final double? max;

  Map<String, Object?> toJson() => <String, Object?>{
        'key': key,
        'label': label,
        'unit': unit,
        'min': min,
        'max': max,
      };

  static FormulaVariable? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final Object? key = json['key'];
    final Object? label = json['label'];
    final Object? unit = json['unit'];
    if (key is! String || label is! String || unit is! String) return null;
    if (!isIdentifier(key) ||
        kFormulaFunctions.contains(key) ||
        kFormulaConstants.contains(key)) {
      return null;
    }
    final Object? minRaw = json['min'];
    final Object? maxRaw = json['max'];
    return FormulaVariable(
      key: key,
      label: label.length > 80 ? label.substring(0, 80) : label,
      unit: unit.length > 20 ? unit.substring(0, 20) : unit,
      min: minRaw is double ? minRaw : null,
      max: maxRaw is double ? maxRaw : null,
    );
  }
}

/// Whether [text] is a legal identifier: ASCII letter or underscore first,
/// then ASCII letters, digits, underscore. Non-ASCII is refused so a
/// homoglyph identifier cannot impersonate a declared variable.
bool isIdentifier(String text) {
  if (text.isEmpty) return false;
  for (int i = 0; i < text.length; i++) {
    final int c = text.codeUnitAt(i);
    final bool letter = (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);
    final bool digit = c >= 0x30 && c <= 0x39;
    final bool underscore = c == 0x5F;
    if (i == 0) {
      if (!(letter || underscore)) return false;
    } else if (!(letter || digit || underscore)) {
      return false;
    }
  }
  return true;
}

// ── tokenizer ────────────────────────────────────────────────────────────────

enum _TokKind { number, identifier, op, lparen, rparen, comma, end }

class _Tok {
  _Tok(this.kind, this.text, {this.number = 0});

  final _TokKind kind;
  final String text;
  final double number;
}

/// Signals a refusal; caught at the [evaluateFormula] boundary.
class _Refused implements Exception {
  _Refused(this.failure);

  final FormulaFailure failure;
}

List<_Tok> _tokenize(String src) {
  final List<_Tok> out = <_Tok>[];
  int i = 0;
  while (i < src.length) {
    final int c = src.codeUnitAt(i);
    if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
      i++;
      continue;
    }
    if ((c >= 0x30 && c <= 0x39) || c == 0x2E) {
      final int start = i;
      bool seenDot = false;
      bool seenExp = false;
      while (i < src.length) {
        final int d = src.codeUnitAt(i);
        if (d >= 0x30 && d <= 0x39) {
          i++;
        } else if (d == 0x2E && !seenDot && !seenExp) {
          seenDot = true;
          i++;
        } else if ((d == 0x65 || d == 0x45) && !seenExp && i > start) {
          int j = i + 1;
          if (j < src.length &&
              (src.codeUnitAt(j) == 0x2B || src.codeUnitAt(j) == 0x2D)) {
            j++;
          }
          if (j >= src.length ||
              src.codeUnitAt(j) < 0x30 ||
              src.codeUnitAt(j) > 0x39) {
            throw _Refused(FormulaFailure(
              FormulaError.unexpectedCharacter,
              'Malformed number in the formula.',
            ));
          }
          seenExp = true;
          i++;
        } else {
          break;
        }
      }
      final String text = src.substring(start, i);
      final double? v = double.tryParse(text);
      if (v == null) {
        throw _Refused(FormulaFailure(
          FormulaError.unexpectedCharacter,
          'Cannot read the number "$text".',
        ));
      }
      out.add(_Tok(_TokKind.number, text, number: v));
      continue;
    }
    if ((c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F) {
      final int start = i;
      while (i < src.length) {
        final int d = src.codeUnitAt(i);
        if ((d >= 0x41 && d <= 0x5A) ||
            (d >= 0x61 && d <= 0x7A) ||
            (d >= 0x30 && d <= 0x39) ||
            d == 0x5F) {
          i++;
        } else {
          break;
        }
      }
      out.add(_Tok(_TokKind.identifier, src.substring(start, i)));
      continue;
    }
    switch (src[i]) {
      case '+':
      case '-':
      case '*':
      case '/':
      case '^':
        out.add(_Tok(_TokKind.op, src[i]));
        i++;
      case '(':
        out.add(_Tok(_TokKind.lparen, '('));
        i++;
      case ')':
        out.add(_Tok(_TokKind.rparen, ')'));
        i++;
      case ',':
        out.add(_Tok(_TokKind.comma, ','));
        i++;
      default:
        // Anything else — including ; = & | $ " ' [ ] { } ` and non-ASCII —
        // is refused before evaluation can see it.
        throw _Refused(FormulaFailure(
          FormulaError.unexpectedCharacter,
          'The character "${src[i]}" is not allowed in a formula.',
        ));
    }
  }
  out.add(_Tok(_TokKind.end, ''));
  return out;
}

// ── parse + evaluate in one walk ─────────────────────────────────────────────

class _Walk {
  _Walk(this.tokens, this.variableKeys, this.values);

  final List<_Tok> tokens;
  final Set<String> variableKeys;
  final Map<String, double> values;
  int i = 0;
  int depth = 0;

  /// Syntax-only mode: shape and names are checked, value-domain checks
  /// (missing values, division by zero, log/sqrt domains, finiteness) are
  /// skipped because no values exist yet.
  bool syntaxOnly = false;

  _Tok get peek => tokens[i];
  _Tok next() => tokens[i++];

  Never refuse(FormulaError error, String message) =>
      throw _Refused(FormulaFailure(error, message));

  void enter() {
    depth++;
    if (depth > kFormulaMaxDepth) {
      refuse(FormulaError.tooDeep, 'The expression is nested too deeply.');
    }
  }

  void exit() {
    depth--;
  }

  /// entry: expr END
  double run() {
    final double v = expr();
    if (peek.kind != _TokKind.end) {
      refuse(
        FormulaError.unexpectedToken,
        'Unexpected "${peek.text}" after the end of the expression.',
      );
    }
    return v;
  }

  double expr() {
    enter();
    try {
      double left = term();
      while (peek.kind == _TokKind.op &&
          (peek.text == '+' || peek.text == '-')) {
        final String op = next().text;
        final double right = term();
        left = op == '+' ? left + right : left - right;
      }
      return left;
    } finally {
      exit();
    }
  }

  double term() {
    enter();
    try {
      double left = factor();
      while (peek.kind == _TokKind.op &&
          (peek.text == '*' || peek.text == '/')) {
        final String op = next().text;
        final double right = factor();
        if (op == '/') {
          if (!syntaxOnly && right == 0.0) {
            refuse(FormulaError.divisionByZero, 'The formula divides by zero.');
          }
          left = left / right;
        } else {
          left = left * right;
        }
      }
      return left;
    } finally {
      exit();
    }
  }

  double factor() {
    enter();
    try {
      final double base = unary();
      if (peek.kind == _TokKind.op && peek.text == '^') {
        next();
        final double exp = factor(); // right-associative
        final double r = math.pow(base, exp).toDouble();
        return syntaxOnly ? r : _finite(r);
      }
      return base;
    } finally {
      exit();
    }
  }

  double unary() {
    if (peek.kind == _TokKind.op && peek.text == '-') {
      next();
      return -unary();
    }
    if (peek.kind == _TokKind.op && peek.text == '+') {
      next();
      return unary();
    }
    return primary();
  }

  double primary() {
    final _Tok t = peek;
    switch (t.kind) {
      case _TokKind.number:
        next();
        return _finite(t.number);
      case _TokKind.lparen:
        next();
        final double v = expr();
        if (peek.kind != _TokKind.rparen) {
          refuse(FormulaError.unbalancedParentheses, 'Missing a closing parenthesis.');
        }
        next();
        return v;
      case _TokKind.identifier:
        next();
        if (peek.kind == _TokKind.lparen) {
          next(); // consume '('
          final String name = t.text;
          if (!kFormulaFunctions.contains(name)) {
            refuse(
              FormulaError.unknownFunction,
              '"$name" is not one of the allowed functions '
              '(${kFormulaFunctions.join(', ')}).',
            );
          }
          final List<double> args = <double>[];
          if (peek.kind != _TokKind.rparen) {
            args.add(expr());
            while (peek.kind == _TokKind.comma) {
              next();
              args.add(expr());
              if (args.length > 4) {
                refuse(
                  FormulaError.wrongArgumentCount,
                  '"$name" takes at most 4 arguments.',
                );
              }
            }
          }
          if (peek.kind != _TokKind.rparen) {
            refuse(FormulaError.unbalancedParentheses, 'Missing a closing parenthesis.');
          }
          next();
          return call(name, args);
        }
        if (t.text == 'pi') return 3.141592653589793;
        if (t.text == 'e') return 2.718281828459045;
        if (variableKeys.contains(t.text)) {
          if (syntaxOnly) return 0;
          final double? v = values[t.text];
          if (v == null) {
            refuse(FormulaError.missingValue, 'A variable value is missing.');
          }
          return v!;
        }
        refuse(
          FormulaError.unknownIdentifier,
          '"${t.text}" is not a declared variable, constant or function.',
        );
      case _TokKind.end:
        refuse(FormulaError.unexpectedToken, 'The expression ends too early.');
      default:
        refuse(FormulaError.unexpectedToken, 'Unexpected "${t.text}".');
    }
  }

  double call(String name, List<double> a) {
    final int expected = switch (name) {
      'sqrt' || 'abs' || 'exp' || 'ln' || 'log10' || 'sin' || 'cos' || 'tan' ||
      'floor' || 'ceil' || 'round' =>
        1,
      'min' || 'max' || 'pow' => 2,
      _ => -1,
    };
    if (a.length != expected) {
      refuse(
        FormulaError.wrongArgumentCount,
        '"$name" takes $expected argument(s), got ${a.length}.',
      );
    }
    switch (name) {
      case 'sqrt':
        if (!syntaxOnly && a[0] < 0) {
          refuse(FormulaError.notFinite, 'sqrt needs a non-negative argument.');
        }
        return syntaxOnly ? math.sqrt(a[0]) : _finite(math.sqrt(a[0]));
      case 'abs':
        return a[0].abs();
      case 'min':
        return a[0] < a[1] ? a[0] : a[1];
      case 'max':
        return a[0] > a[1] ? a[0] : a[1];
      case 'pow':
        final double pw = math.pow(a[0], a[1]).toDouble();
        return syntaxOnly ? pw : _finite(pw);
      case 'exp':
        return syntaxOnly ? math.exp(a[0]) : _finite(math.exp(a[0]));
      case 'ln':
        if (!syntaxOnly && a[0] <= 0) {
          refuse(FormulaError.notFinite, 'ln needs a positive argument.');
        }
        return syntaxOnly ? math.log(a[0]) : _finite(math.log(a[0]));
      case 'log10':
        if (!syntaxOnly && a[0] <= 0) {
          refuse(FormulaError.notFinite, 'log10 needs a positive argument.');
        }
        final double lg = math.log(a[0]) / math.log(10.0);
        return syntaxOnly ? lg : _finite(lg);
      case 'sin':
        return syntaxOnly ? math.sin(a[0]) : _finite(math.sin(a[0]));
      case 'cos':
        return syntaxOnly ? math.cos(a[0]) : _finite(math.cos(a[0]));
      case 'tan':
        return syntaxOnly ? math.tan(a[0]) : _finite(math.tan(a[0]));
      case 'floor':
        return a[0].floorToDouble();
      case 'ceil':
        return a[0].ceilToDouble();
      case 'round':
        return a[0].roundToDouble();
      default:
        refuse(
          FormulaError.unknownFunction,
          '"$name" is not an allowed function.',
        );
    }
  }

  double _finite(double v) {
    if (!syntaxOnly && !v.isFinite) {
      refuse(FormulaError.notFinite, 'The result is not a finite number.');
    }
    return v;
  }
}

// ── public API ───────────────────────────────────────────────────────────────

/// Checks syntax and names without evaluating. Returns null when the
/// expression is acceptable, or the refusal explaining why not.
FormulaFailure? validateFormulaExpression(
  String expression,
  List<FormulaVariable> variables,
) {
  if (expression.trim().isEmpty) {
    return const FormulaFailure(FormulaError.empty, 'The formula is empty.');
  }
  if (expression.length > kFormulaMaxExpressionLength) {
    return FormulaFailure(
      FormulaError.tooLong,
      'The formula is longer than $kFormulaMaxExpressionLength characters.',
    );
  }
  try {
    final List<_Tok> toks = _tokenize(expression);
    // Syntax-only walk: names, shape and arity are checked; value-domain
    // checks are skipped because no values exist yet (they run on every
    // evaluation instead).
    final _Walk walk = _Walk(
      toks,
      <String>{for (final FormulaVariable v in variables) v.key},
      <String, double>{},
    );
    walk.syntaxOnly = true;
    walk.run();
    return null;
  } on _Refused catch (e) {
    return e.failure;
  }
}

/// Evaluates [expression] with [values] (key → number in the variable's
/// declared unit).
FormulaEvaluation evaluateFormula(
  String expression,
  List<FormulaVariable> variables,
  Map<String, double> values,
) {
  if (expression.trim().isEmpty) {
    return const FormulaEvaluation.fail(
      FormulaFailure(FormulaError.empty, 'The formula is empty.'),
    );
  }
  if (expression.length > kFormulaMaxExpressionLength) {
    return FormulaEvaluation.fail(FormulaFailure(
      FormulaError.tooLong,
      'The formula is longer than $kFormulaMaxExpressionLength characters.',
    ));
  }

  // Presence and bounds for every declared variable, before arithmetic.
  for (final FormulaVariable v in variables) {
    final double? value = values[v.key];
    if (value == null) {
      return FormulaEvaluation.fail(FormulaFailure(
        FormulaError.missingValue,
        '${v.label} is required.',
      ));
    }
    if (!value.isFinite) {
      return FormulaEvaluation.fail(FormulaFailure(
        FormulaError.notFinite,
        '${v.label} must be a finite number.',
      ));
    }
    if (v.min != null && value < v.min!) {
      return FormulaEvaluation.fail(FormulaFailure(
        FormulaError.valueOutOfBounds,
        '${v.label} must be at least ${v.min} (entered $value).',
      ));
    }
    if (v.max != null && value > v.max!) {
      return FormulaEvaluation.fail(FormulaFailure(
        FormulaError.valueOutOfBounds,
        '${v.label} must be at most ${v.max} (entered $value).',
      ));
    }
  }

  try {
    final List<_Tok> toks = _tokenize(expression);
    final _Walk walk = _Walk(
      toks,
      <String>{for (final FormulaVariable v in variables) v.key},
      values,
    );
    final double result = walk.run();
    if (!result.isFinite) {
      return const FormulaEvaluation.fail(FormulaFailure(
        FormulaError.notFinite,
        'The result is not a finite number.',
      ));
    }
    return FormulaEvaluation.value(result);
  } on _Refused catch (e) {
    return FormulaEvaluation.fail(e.failure);
  }
}
