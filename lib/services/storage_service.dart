import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class StorageService {
  static Future<String> saveReceipt(
    String tempPath,
    String filename,
  ) async {
    final dir = await getApplicationDocumentsDirectory();

    final receiptsDir = Directory(
      p.join(dir.path, 'receipts'),
    );

    if (!await receiptsDir.exists()) {
      await receiptsDir.create();
    }

    final destPath = p.join(receiptsDir.path, filename);

    await File(tempPath).copy(destPath);

    return destPath;
  }

  static Future<String> getReceiptPath(String filename) async {
    final dir = await getApplicationDocumentsDirectory();

    return p.join(
      dir.path,
      'receipts',
      filename,
    );
  }
}