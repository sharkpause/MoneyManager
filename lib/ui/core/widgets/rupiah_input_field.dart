import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/formatters/rupiah_calculator_engine.dart';
import '../../../core/formatters/rupiah_formatter.dart';
import 'keyboard_dismiss.dart';

class RupiahTextInputFormatter extends TextInputFormatter {
  const RupiahTextInputFormatter({this.allowNegative = false});

  final bool allowNegative;

  static bool isAsciiDigit(String character) {
    final codeUnit = character.codeUnitAt(0);
    return codeUnit >= 48 && codeUnit <= 57;
  }

  static String extractSignificantChars(String text, {required bool allowNegative}) {
    final buffer = StringBuffer();
    var hasMinus = false;
    var hasDigits = false;
    for (var index = 0; index < text.length; index++) {
      final character = text[index];
      if (allowNegative && character == '-' && !hasMinus && !hasDigits) {
        buffer.write('-');
        hasMinus = true;
      } else if (isAsciiDigit(character)) {
        buffer.write(character);
        hasDigits = true;
      }
    }
    return buffer.toString();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return TextEditingValue.empty;
    }

    final rawExtent = newValue.selection.extentOffset;
    final clampedExtent = rawExtent < 0
        ? newValue.text.length
        : rawExtent.clamp(0, newValue.text.length);

    final significantList = <String>[];
    var significantBeforeCursor = 0;
    var hasMinus = false;
    var hasDigits = false;

    for (var index = 0; index < newValue.text.length; index++) {
      final character = newValue.text[index];
      var accepted = false;
      if (allowNegative && character == '-' && !hasMinus && !hasDigits) {
        significantList.add('-');
        hasMinus = true;
        accepted = true;
      } else if (isAsciiDigit(character)) {
        significantList.add(character);
        hasDigits = true;
        accepted = true;
      }
      if (accepted && index < clampedExtent) {
        significantBeforeCursor++;
      }
    }

    // Backspacing right after a thousand separator removes the preceding digit instead of being swallowed.
    final oldSignificant = extractSignificantChars(oldValue.text, allowNegative: allowNegative);
    final newSignificantJoined = significantList.join();
    if (newValue.text.length == oldValue.text.length - 1 &&
        newSignificantJoined == oldSignificant &&
        significantBeforeCursor > 0) {
      final previousChar = significantList[significantBeforeCursor - 1];
      if (previousChar != '-') {
        significantList.removeAt(significantBeforeCursor - 1);
        significantBeforeCursor--;
      }
    }

    if (significantList.isEmpty) {
      return TextEditingValue.empty;
    }

    final startsWithMinus = significantList.first == '-';
    var digits = (startsWithMinus ? significantList.sublist(1) : significantList).join();

    if (digits.length > 1) {
      var leadingZeros = 0;
      while (leadingZeros < digits.length - 1 && digits[leadingZeros] == '0') {
        leadingZeros++;
      }
      if (leadingZeros > 0) {
        digits = digits.substring(leadingZeros);
        final minCursorOffset = startsWithMinus ? 1 : 0;
        significantBeforeCursor = math.max(minCursorOffset, significantBeforeCursor - leadingZeros);
      }
    }

    final groupedDigits = RupiahFormatter.formatGroupedDigits(digits);
    final formattedText = startsWithMinus ? '-$groupedDigits' : groupedDigits;

    var mappedOffset = 0;
    var significantSeen = 0;
    while (mappedOffset < formattedText.length && significantSeen < significantBeforeCursor) {
      final character = formattedText[mappedOffset];
      if (character == '-' || isAsciiDigit(character)) {
        significantSeen++;
      }
      mappedOffset++;
    }

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: mappedOffset),
    );
  }
}

class RupiahInputField extends StatelessWidget {
  const RupiahInputField({
    super.key,
    required this.controller,
    required this.labelText,
    this.helperText,
    this.allowNegative = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String labelText;
  final String? helperText;
  final bool allowNegative;
  final ValueChanged<String>? onChanged;

  Future<void> openCalculator(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final initialAmountRp = RupiahFormatter.tryParse(controller.text);
    final calculatedRp = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (sheetContext) =>
          RupiahCalculatorSheet(initialAmountRp: initialAmountRp, allowNegative: allowNegative),
    );
    if (calculatedRp == null) return;

    final formattedDigits = RupiahFormatter.formatDigits(calculatedRp);
    controller.value = TextEditingValue(
      text: formattedDigits,
      selection: TextSelection.collapsed(offset: formattedDigits.length),
    );
    onChanged?.call(formattedDigits);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(signed: allowNegative),
            inputFormatters: [RupiahTextInputFormatter(allowNegative: allowNegative)],
            onTapOutside: KeyboardDismiss.onTapOutside,
            onChanged: onChanged,
            decoration: InputDecoration(
              labelText: labelText,
              prefixText: 'Rp ',
              helperText: helperText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: 'Calculator',
          onPressed: () => openCalculator(context),
          icon: const Icon(Icons.calculate_outlined),
        ),
      ],
    );
  }
}

class RupiahCalculatorSheet extends StatefulWidget {
  const RupiahCalculatorSheet({super.key, this.initialAmountRp, this.allowNegative = false});

  final int? initialAmountRp;
  final bool allowNegative;

  @override
  State<RupiahCalculatorSheet> createState() => RupiahCalculatorSheetState();
}

class RupiahCalculatorSheetState extends State<RupiahCalculatorSheet> {
  late String rawExpression;

  @override
  void initState() {
    super.initState();
    final initialAmount = widget.initialAmountRp;
    rawExpression = initialAmount != null && initialAmount != 0 ? initialAmount.toString() : '';
  }

  String currentNumberToken() {
    for (var index = rawExpression.length - 1; index >= 0; index--) {
      if (RupiahCalculatorEngine.isBinaryOperator(rawExpression[index]) ||
          rawExpression[index] == '%') {
        return rawExpression.substring(index + 1);
      }
    }
    return rawExpression;
  }

  void appendDigits(String digits) {
    setState(() {
      if (rawExpression.endsWith('%')) {
        rawExpression = '$rawExpression*$digits';
        return;
      }
      final token = currentNumberToken();
      if (token == '0') {
        final replacement = digits == '000' ? '0' : digits;
        rawExpression = rawExpression.substring(0, rawExpression.length - 1) + replacement;
        return;
      }
      rawExpression = '$rawExpression$digits';
    });
  }

  void appendDecimalPoint() {
    setState(() {
      if (rawExpression.endsWith('%')) {
        rawExpression = '$rawExpression*0.';
        return;
      }
      final token = currentNumberToken();
      if (token.contains('.')) {
        return;
      }
      if (token.isEmpty) {
        rawExpression = '${rawExpression}0.';
      } else {
        rawExpression = '$rawExpression.';
      }
    });
  }

  void appendOperator(String operatorSymbol) {
    setState(() {
      if (rawExpression.isEmpty) {
        if (operatorSymbol == '-') {
          rawExpression = '-';
        }
        return;
      }
      if (rawExpression == '-') {
        return;
      }
      final lastChar = rawExpression[rawExpression.length - 1];
      if (RupiahCalculatorEngine.isBinaryOperator(lastChar)) {
        rawExpression = '${rawExpression.substring(0, rawExpression.length - 1)}$operatorSymbol';
        return;
      }
      if (lastChar == '.') {
        rawExpression = '${rawExpression}0$operatorSymbol';
        return;
      }
      rawExpression = '$rawExpression$operatorSymbol';
    });
  }

  void appendPercent() {
    if (rawExpression.isEmpty) return;
    final lastChar = rawExpression[rawExpression.length - 1];
    if (RupiahCalculatorEngine.isBinaryOperator(lastChar) || lastChar == '.') {
      return;
    }
    setState(() {
      rawExpression = '$rawExpression%';
    });
  }

  void clearExpression() {
    setState(() {
      rawExpression = '';
    });
  }

  void backspaceExpression() {
    if (rawExpression.isEmpty) return;
    setState(() {
      rawExpression = rawExpression.substring(0, rawExpression.length - 1);
    });
  }

  void commitEvaluation() {
    final evaluatedRp = RupiahCalculatorEngine.evaluateToRupiah(rawExpression);
    if (evaluatedRp == null) return;
    setState(() {
      rawExpression = evaluatedRp.toString();
    });
  }

  void cancelSheet() {
    Navigator.of(context).pop();
  }

  void applyResult() {
    final evaluatedRp = RupiahCalculatorEngine.evaluateToRupiah(rawExpression);
    if (evaluatedRp == null) return;
    if (!widget.allowNegative && evaluatedRp < 0) return;
    Navigator.of(context).pop(evaluatedRp);
  }

  KeyEventResult handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final logicalKey = event.logicalKey;
    if (logicalKey == LogicalKeyboardKey.escape) {
      cancelSheet();
      return KeyEventResult.handled;
    }
    if (logicalKey == LogicalKeyboardKey.backspace) {
      backspaceExpression();
      return KeyEventResult.handled;
    }
    if (logicalKey == LogicalKeyboardKey.delete) {
      clearExpression();
      return KeyEventResult.handled;
    }
    if (logicalKey == LogicalKeyboardKey.enter || logicalKey == LogicalKeyboardKey.numpadEnter) {
      applyResult();
      return KeyEventResult.handled;
    }

    final character = event.character;
    if (character == null || character.isEmpty) {
      return KeyEventResult.ignored;
    }
    if (RupiahTextInputFormatter.isAsciiDigit(character)) {
      appendDigits(character);
      return KeyEventResult.handled;
    }
    switch (character) {
      case '.':
        appendDecimalPoint();
        return KeyEventResult.handled;
      case '+':
      case '-':
      case '*':
      case '/':
        appendOperator(character);
        return KeyEventResult.handled;
      case '%':
        appendPercent();
        return KeyEventResult.handled;
      case '=':
        commitEvaluation();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  Widget buildKeypadButton({
    required BuildContext context,
    required String label,
    required VoidCallback onPressed,
    bool isOperator = false,
    bool isPrimary = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final backgroundColor = isPrimary
        ? colorScheme.primary
        : isOperator
        ? colorScheme.secondaryContainer
        : colorScheme.surfaceContainerHigh;
    final foregroundColor = isPrimary
        ? colorScheme.onPrimary
        : isOperator
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurface;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: backgroundColor,
            foregroundColor: foregroundColor,
            minimumSize: const Size(0, 64),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: onPressed,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(color: foregroundColor, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final evaluatedRp = rawExpression.isEmpty
        ? 0
        : RupiahCalculatorEngine.evaluateToRupiah(rawExpression);
    final isNegativeBlocked = !widget.allowNegative && evaluatedRp != null && evaluatedRp < 0;
    final canApply = evaluatedRp != null && !isNegativeBlocked;

    final String previewText;
    final Color previewColor;
    if (evaluatedRp == null) {
      previewText = 'Incomplete expression';
      previewColor = colorScheme.onSurfaceVariant;
    } else if (isNegativeBlocked) {
      previewText = '${RupiahFormatter.format(evaluatedRp)} (cannot be negative)';
      previewColor = colorScheme.error;
    } else {
      previewText = RupiahFormatter.format(evaluatedRp);
      previewColor = colorScheme.primary;
    }

    return Focus(
      autofocus: true,
      onKeyEvent: handleKeyEvent,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    TextButton(onPressed: cancelSheet, child: const Text('Cancel')),
                    Expanded(
                      child: Text(
                        'Calculator',
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    FilledButton(
                      onPressed: canApply ? applyResult : null,
                      child: const Text('Apply'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        child: Text(
                          RupiahCalculatorEngine.formatExpressionForDisplay(rawExpression),
                          style: textTheme.titleMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        previewText,
                        textAlign: TextAlign.end,
                        style: textTheme.headlineMedium?.copyWith(
                          color: previewColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    buildKeypadButton(
                      context: context,
                      label: 'C',
                      isOperator: true,
                      onPressed: clearExpression,
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '%',
                      isOperator: true,
                      onPressed: appendPercent,
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '⌫',
                      isOperator: true,
                      onPressed: backspaceExpression,
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '÷',
                      isOperator: true,
                      onPressed: () => appendOperator('/'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    buildKeypadButton(
                      context: context,
                      label: '1',
                      onPressed: () => appendDigits('1'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '2',
                      onPressed: () => appendDigits('2'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '3',
                      onPressed: () => appendDigits('3'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '×',
                      isOperator: true,
                      onPressed: () => appendOperator('*'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    buildKeypadButton(
                      context: context,
                      label: '4',
                      onPressed: () => appendDigits('4'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '5',
                      onPressed: () => appendDigits('5'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '6',
                      onPressed: () => appendDigits('6'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '−',
                      isOperator: true,
                      onPressed: () => appendOperator('-'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    buildKeypadButton(
                      context: context,
                      label: '7',
                      onPressed: () => appendDigits('7'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '8',
                      onPressed: () => appendDigits('8'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '9',
                      onPressed: () => appendDigits('9'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '+',
                      isOperator: true,
                      onPressed: () => appendOperator('+'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    buildKeypadButton(
                      context: context,
                      label: '000',
                      onPressed: () => appendDigits('000'),
                    ),
                    buildKeypadButton(
                      context: context,
                      label: '0',
                      onPressed: () => appendDigits('0'),
                    ),
                    buildKeypadButton(context: context, label: '.', onPressed: appendDecimalPoint),
                    buildKeypadButton(
                      context: context,
                      label: '=',
                      isPrimary: true,
                      onPressed: commitEvaluation,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
