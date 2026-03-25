import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/receipt.dart';
import '../../services/database_service.dart';
import '../../services/storage_service.dart';

/// The provider — any widget can watch this to get receipts
final receiptsProvider =
    AsyncNotifierProvider<ReceiptsNotifier, List<Receipt>>(
  ReceiptsNotifier.new,
);

class ReceiptsNotifier extends AsyncNotifier<List<Receipt>> {
  /// Called once when the provider is first used
  @override
  Future<List<Receipt>> build() async {
    return DatabaseService.getAll();
  }

  /// Add a receipt — inserts to DB then reloads
  Future<void> add(Receipt receipt) async {
    await DatabaseService.insert(receipt);

    ref.invalidateSelf(); // triggers rebuild
    await future; // wait for rebuild to complete
  }

  /// Delete a receipt — removes from DB and disk
  Future<void> remove(Receipt receipt) async {
    await DatabaseService.delete(receipt.id);

    try {
      final path =
          await StorageService.getReceiptPath(receipt.filename);
      final file = File(path);

      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}

    ref.invalidateSelf();
    await future;
  }
}