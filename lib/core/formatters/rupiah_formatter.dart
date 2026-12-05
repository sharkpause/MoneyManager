abstract final class RupiahFormatter {
  static String format(int amountRp) {
    final isNegative = amountRp < 0;
    final digits = amountRp.abs().toString();
    final buffer = StringBuffer();

    for (var index = 0; index < digits.length; index++) {
      final remainingDigits = digits.length - index;
      if (index > 0 && remainingDigits % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[index]);
    }

    return '${isNegative ? '-' : ''}Rp $buffer';
  }
}
