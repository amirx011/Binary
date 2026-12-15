/// Small text helpers shared by the form and the free-text parser.
library;

const String _persianDigits = '۰۱۲۳۴۵۶۷۸۹';
const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const String _latinDigits = '0123456789';

/// Converts Persian/Arabic digits to ASCII and normalises Arabic yeh/kaf.
String normalizeText(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final char = String.fromCharCode(rune);
    final persianIndex = _persianDigits.indexOf(char);
    final arabicIndex = _arabicDigits.indexOf(char);
    if (persianIndex >= 0) {
      buffer.write(_latinDigits[persianIndex]);
    } else if (arabicIndex >= 0) {
      buffer.write(_latinDigits[arabicIndex]);
    } else if (char == 'ي') {
      buffer.write('ی');
    } else if (char == 'ك') {
      buffer.write('ک');
    } else if (char == '\u200c') {
      // ZWNJ is only meaningful for display, not for matching.
      continue;
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString().trim().toLowerCase();
}

/// Parses a loose numeric field ("۱٬۲۰۰", "1,200.5", " 1200 ").
double? parseLooseNumber(String? value) {
  if (value == null) {
    return null;
  }
  final cleaned = normalizeText(value)
      .replaceAll(RegExp(r'[,\u066c\u060c\s]'), '')
      .replaceAll('٬', '');
  if (cleaned.isEmpty) {
    return null;
  }
  return double.tryParse(cleaned);
}

/// Parses an optional integer field.
int? parseLooseInt(String? value) {
  final number = parseLooseNumber(value);
  if (number == null || !number.isFinite) {
    return null;
  }
  return number.round();
}

/// Converts Latin digits to Persian digits for display.
String toPersianDigits(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final char = String.fromCharCode(rune);
    final index = _latinDigits.indexOf(char);
    buffer.write(index >= 0 ? _persianDigits[index] : char);
  }
  return buffer.toString();
}
