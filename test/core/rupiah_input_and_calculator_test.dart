import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/formatters/rupiah_calculator_engine.dart';
import 'package:money_manager/core/formatters/rupiah_formatter.dart';
import 'package:money_manager/ui/core/widgets/rupiah_input_field.dart';

void main() {
  group('RupiahFormatter digits and parsing', () {
    test('formatDigits formats numbers without prefix', () {
      expect(RupiahFormatter.formatDigits(0), '0');
      expect(RupiahFormatter.formatDigits(50000), '50.000');
      expect(RupiahFormatter.formatDigits(-19000000), '-19.000.000');
    });

    test('tryParse handles plain digits, formatted values, and invalid inputs', () {
      expect(RupiahFormatter.tryParse('50.000'), 50000);
      expect(RupiahFormatter.tryParse('Rp 1.250.000'), 1250000);
      expect(RupiahFormatter.tryParse('-19.000.000'), -19000000);
      expect(RupiahFormatter.tryParse('0'), 0);
      expect(RupiahFormatter.tryParse(''), isNull);
      expect(RupiahFormatter.tryParse('   '), isNull);
      expect(RupiahFormatter.tryParse('-'), isNull);
      expect(RupiahFormatter.tryParse('abc'), isNull);
    });
  });

  group('RupiahTextInputFormatter', () {
    const unsignedFormatter = RupiahTextInputFormatter();
    const signedFormatter = RupiahTextInputFormatter(allowNegative: true);

    test('formats typed digits and preserves cursor position', () {
      final typed = unsignedFormatter.formatEditUpdate(
        const TextEditingValue(text: '5.000'),
        const TextEditingValue(
          text: '5.0000',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(typed.text, '50.000');
      expect(typed.selection.baseOffset, 6);

      // Inserting a digit in the middle shifts the cursor accurately across dots.
      final midInsert = unsignedFormatter.formatEditUpdate(
        const TextEditingValue(
          text: '50.000',
          selection: TextSelection.collapsed(offset: 2),
        ),
        const TextEditingValue(
          text: '505.000',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(midInsert.text, '505.000');
      expect(midInsert.selection.baseOffset, 3);
    });

    test('backspacing immediately after a thousand separator removes preceding digit', () {
      final result = unsignedFormatter.formatEditUpdate(
        const TextEditingValue(
          text: '50.000',
          selection: TextSelection.collapsed(offset: 3),
        ),
        const TextEditingValue(
          text: '50000',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      expect(result.text, '5.000');
      expect(result.selection.baseOffset, 1);
    });

    test('collapses leading zeros and respects allowNegative flag', () {
      final collapsedZeros = unsignedFormatter.formatEditUpdate(
        const TextEditingValue(text: '0'),
        const TextEditingValue(
          text: '05000',
          selection: TextSelection.collapsed(offset: 5),
        ),
      );
      expect(collapsedZeros.text, '5.000');
      expect(collapsedZeros.selection.baseOffset, 5);

      final strippedNegative = unsignedFormatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '-50000',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(strippedNegative.text, '50.000');

      final keptNegative = signedFormatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '-50000',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(keptNegative.text, '-50.000');
      expect(keptNegative.selection.baseOffset, 7);
    });
  });

  group('RupiahCalculatorEngine', () {
    test('evaluates arithmetic with precedence, decimals, and percentages', () {
      expect(RupiahCalculatorEngine.evaluateToRupiah('10000+2000*3'), 16000);
      expect(RupiahCalculatorEngine.evaluateToRupiah('100000*1.11'), 111000);
      expect(RupiahCalculatorEngine.evaluateToRupiah('100000*11%'), 11000);
      expect(RupiahCalculatorEngine.evaluateToRupiah('100000/50%'), 200000);
      expect(RupiahCalculatorEngine.evaluateToRupiah('100000+11%'), 100000);
      expect(RupiahCalculatorEngine.evaluateToRupiah('100/3'), 33);
      expect(RupiahCalculatorEngine.evaluateToRupiah('10000-15000'), -5000);
      expect(RupiahCalculatorEngine.evaluateToRupiah('-5000+2000'), -3000);
      expect(RupiahCalculatorEngine.evaluateToRupiah('10000/0'), isNull);
      expect(RupiahCalculatorEngine.evaluateToRupiah('10000+'), isNull);
      expect(RupiahCalculatorEngine.evaluateToRupiah('%'), isNull);
      expect(RupiahCalculatorEngine.evaluateToRupiah(''), isNull);
    });

    test('formats expressions with thousand grouping while keeping decimals', () {
      expect(
        RupiahCalculatorEngine.formatExpressionForDisplay('100000*1.11+25000'),
        '100.000 × 1.11 + 25.000',
      );
      expect(
        RupiahCalculatorEngine.formatExpressionForDisplay('-50000/2'),
        '-50.000 ÷ 2',
      );
      expect(RupiahCalculatorEngine.formatExpressionForDisplay(''), '0');
    });
  });
}
