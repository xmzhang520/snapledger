class ParsedReceipt {
  final String vendor;
  final String amount;
  final String date;
  final String rawText;

  const ParsedReceipt({
    required this.vendor,
    required this.amount,
    required this.date,
    required this.rawText,
  });
}

class ReceiptParser {
  static ParsedReceipt parse(String rawText) {
    final lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    return ParsedReceipt(
      vendor: _extractVendor(lines),
      amount: _extractAmount(rawText),
      date:   _extractDate(rawText),
      rawText: rawText,
    );
  }

  // ── Vendor ───────────────────────────────────────────────────────
  // Usually the first meaningful line — longest uppercase word cluster
  static String _extractVendor(List<String> lines) {
    if (lines.isEmpty) return 'Unknown';

    // Prefer first line that is mostly uppercase letters (brand name)
    for (final line in lines.take(5)) {
      final letters = line.replaceAll(RegExp(r'[^a-zA-Z]'), '');
      if (letters.length >= 3 &&
          letters == letters.toUpperCase() &&
          !line.contains(RegExp(r'\d'))) {
        return line.length > 30
            ? line.substring(0, 30)
            : line;
      }
    }
    // Fallback: just use the first non-empty line
    return lines.first.length > 30
        ? lines.first.substring(0, 30)
        : lines.first;
  }

  // ── Amount ────────────────────────────────────────────────────────
  // Find the largest number that looks like a price (e.g. 18.50)
  // Usually the TOTAL is the biggest number on the receipt
  static String _extractAmount(String text) {
    // Look for "TOTAL" line first — most reliable
    final totalRegex = RegExp(
      r'(?:TOTAL|Total|AMOUNT|Amount|JUMLAH)\s*[:\s]*(\d+[.,]\d{2})',
    );
    final totalMatch = totalRegex.firstMatch(text);
    if (totalMatch != null) {
      return totalMatch.group(1)!.replaceAll(',', '.');
    }

    // Fallback: find all prices and return the largest
    final priceRegex = RegExp(r'\b(\d{1,6}[.,]\d{2})\b');
    final matches = priceRegex
        .allMatches(text)
        .map((m) => m.group(1)!.replaceAll(',', '.'))
        .map(double.tryParse)
        .whereType<double>()
        .toList();

    if (matches.isEmpty) return '';
    matches.sort();
    return matches.last.toStringAsFixed(2);
  }

  // ── Date ──────────────────────────────────────────────────────────
  // Try multiple date formats common on receipts
  static String _extractDate(String text) {
    final patterns = [
      // DD/MM/YYYY or DD-MM-YYYY
      RegExp(r'\b(\d{2})[\/\-](\d{2})[\/\-](\d{4})\b'),
      // YYYY/MM/DD or YYYY-MM-DD
      RegExp(r'\b(\d{4})[\/\-](\d{2})[\/\-](\d{2})\b'),
      // DD MMM YYYY — e.g. 15 Mar 2024
      RegExp(r'\b(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\w*\s+(\d{4})\b',
          caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) return match.group(0)!;
    }
    // Default to today if no date found
    return DateTime.now().toIso8601String().substring(0, 10);
  }
}
