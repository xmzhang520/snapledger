 class FileNamingService {
  static String generate({
    required DateTime date,
    required String vendor,
    required String amount,
    required String category,
  }) 

  {
    final dateStr = date.toIso8601String().substring(0, 10);

    final vendorClean = vendor
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .substring(0, vendor.length.clamp(0, 20));

    final amountClean = amount.replaceAll(',', '.');

    return '${dateStr}_${vendorClean}_${amountClean}_$category.jpg';
  }
}