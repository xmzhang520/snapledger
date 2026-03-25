class Receipt {
  final String id;
  final DateTime date;
  final String vendor;
  final double amount;
  final String category;
  final String currency;
  final String filename;
  final String? notes;

  const Receipt({
    required this.id,
    required this.date,
    required this.vendor,
    required this.amount,
    required this.category,
    required this.currency,
    required this.filename,
    this.notes,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'date': date.toIso8601String(),
    'vendor': vendor,
    'amount': amount,
    'category': category,
    'currency': currency,
    'filename': filename,
    'notes': notes,
  };

  factory Receipt.fromMap(Map<String, dynamic> map) => Receipt(
    id: map['id'],
    date: DateTime.parse(map['date']),
    vendor: map['vendor'],
    amount: map['amount'],
    category: map['category'],
    currency: map['currency'],
    filename: map['filename'],
    notes: map['notes'],
  );
}
