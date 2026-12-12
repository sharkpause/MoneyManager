abstract final class RupiahFormatter {
  static String formatGroupedDigits(String digits) {
    if (digits.isEmpty) return '';
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      final remainingDigits = digits.length - index;
      if (index > 0 && remainingDigits % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[index]);
    }
    return buffer.toString();
  }

  static String formatDigits(int amountRp) {
    final isNegative = amountRp < 0;
    final groupedDigits = formatGroupedDigits(amountRp.abs().toString());
    return '${isNegative ? '-' : ''}$groupedDigits';
  }

  static String format(int amountRp) {
    final isNegative = amountRp < 0;
    final groupedDigits = formatGroupedDigits(amountRp.abs().toString());
    return '${isNegative ? '-' : ''}Rp $groupedDigits';
  }

  static int? tryParse(String text) {
    final cleaned = text
        .replaceAll('Rp', '')
        .replaceAll('rp', '')
        .replaceAll('.', '')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
    if (cleaned.isEmpty || cleaned == '-') {
      return null;
    }
    return int.tryParse(cleaned);
  }
}
