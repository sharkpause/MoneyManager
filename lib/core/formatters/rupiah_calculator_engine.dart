import 'package:math_expressions/math_expressions.dart';

import 'rupiah_formatter.dart';

abstract final class RupiahCalculatorEngine {
  static final GrammarParser expressionParser = GrammarParser();
  static final RealEvaluator expressionEvaluator = RealEvaluator();
  static final RegExp allowedCharactersPattern = RegExp(r'^[0-9+\-*/%.]+$');
  static final RegExp numberPercentPattern = RegExp(r'(\d+(?:\.\d+)?)%');
  static final RegExp groupPercentPattern = RegExp(r'(\([^()]+\))%');

  static double? evaluate(String rawExpression) {
    final normalized = rawExpression.replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty || !allowedCharactersPattern.hasMatch(normalized)) {
      return null;
    }
    final lastCharacter = normalized[normalized.length - 1];
    if (isBinaryOperator(lastCharacter)) {
      return null;
    }

    final prepared = expandPercentages(normalized);
    if (prepared == null) {
      return null;
    }

    try {
      final parsedExpression = expressionParser.parse(prepared);
      final numericResult = expressionEvaluator.evaluate(parsedExpression);
      final doubleResult = numericResult.toDouble();
      if (doubleResult.isNaN || doubleResult.isInfinite) {
        return null;
      }
      return doubleResult;
    } catch (_) {
      return null;
    }
  }

  static String? expandPercentages(String expression) {
    var updated = expression.replaceAllMapped(
      numberPercentPattern,
      (match) => '(${match.group(1)}/100)',
    );
    while (groupPercentPattern.hasMatch(updated)) {
      updated = updated.replaceAllMapped(
        groupPercentPattern,
        (match) => '(${match.group(1)}/100)',
      );
    }
    if (updated.contains('%')) {
      return null;
    }
    return updated;
  }

  static int? evaluateToRupiah(String rawExpression) {
    return evaluate(rawExpression)?.round();
  }

  static String formatExpressionForDisplay(String rawExpression) {
    final normalized = rawExpression.replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty) {
      return '0';
    }

    final buffer = StringBuffer();
    var index = 0;
    while (index < normalized.length) {
      final character = normalized[index];
      if (isDigitOrDot(character)) {
        final tokenStart = index;
        while (index < normalized.length && isDigitOrDot(normalized[index])) {
          index++;
        }
        final numberToken = normalized.substring(tokenStart, index);
        if (numberToken.contains('.')) {
          buffer.write(numberToken);
        } else {
          buffer.write(RupiahFormatter.formatGroupedDigits(numberToken));
        }
        continue;
      }

      switch (character) {
        case '*':
          buffer.write(' × ');
        case '/':
          buffer.write(' ÷ ');
        case '+':
          buffer.write(' + ');
        case '-':
          final isUnaryMinus =
              index == 0 || isBinaryOperator(normalized[index - 1]);
          buffer.write(isUnaryMinus ? '-' : ' − ');
        case '%':
          buffer.write('%');
        default:
          buffer.write(character);
      }
      index++;
    }
    return buffer.toString();
  }

  static bool isDigitOrDot(String character) {
    final codeUnit = character.codeUnitAt(0);
    return (codeUnit >= 48 && codeUnit <= 57) || character == '.';
  }

  static bool isBinaryOperator(String character) {
    return character == '+' ||
        character == '-' ||
        character == '*' ||
        character == '/';
  }
}
